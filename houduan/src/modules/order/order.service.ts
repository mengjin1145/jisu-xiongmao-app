import { BadRequestException, ForbiddenException, Injectable, Logger, NotFoundException, OnModuleDestroy, OnModuleInit, UnauthorizedException } from '@nestjs/common';
import { randomBytes } from 'crypto';
import { PrismaService } from '../../prisma/prisma.service';
import { WechatPayService } from '../integration/wechat-pay.service';
import { PayGatewayService } from '../integration/pay-gateway.service';
import { WechatMpService, MpPropPlan } from '../integration/wechat-mp.service';
import { PlanService } from '../plan/plan.service';
import { addPlanDuration, planMonths } from '../../common/utils';

const PENDING_TTL_MS = 60_000;
const MP_VIRTUAL_PENDING_TTL_MS = 30 * 60_000;

@Injectable()
export class OrderService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(OrderService.name);
  private cleaner?: NodeJS.Timeout;

  constructor(
    private prisma: PrismaService,
    private wechat: WechatPayService,
    private gateway: PayGatewayService,
    private mp: WechatMpService,
    private plans: PlanService,
  ) {}

  onModuleInit() {
    void this.cleanupExpiredPending();
    this.cleaner = setInterval(() => {
      void this.cleanupExpiredPending();
    }, 15_000);
  }

  onModuleDestroy() {
    if (this.cleaner) clearInterval(this.cleaner);
  }

  /** App 待支付 60 秒；小程序虚拟支付 30 分钟 */
  async cleanupExpiredPending() {
    const appBefore = new Date(Date.now() - PENDING_TTL_MS);
    const mpBefore = new Date(Date.now() - MP_VIRTUAL_PENDING_TTL_MS);
    const result = await this.prisma.order.deleteMany({
      where: {
        payStatus: 'pending',
        OR: [
          { channel: { not: 'mp_virtual' }, createdAt: { lt: appBefore } },
          { channel: 'mp_virtual', createdAt: { lt: mpBefore } },
        ],
      },
    });
    if (result.count > 0) {
      this.logger.log(`已清理超时待支付订单 ${result.count} 笔`);
    }
    return result.count;
  }

  async listPlans() {
    const list = await this.plans.listEnabled();
    return list.map((plan) => ({
      type: plan.type,
      name: plan.name,
      amount: plan.amount,
      days: plan.days,
      months: planMonths(plan.type, plan.days) || 0,
      quota: plan.quota,
      kind: plan.kind,
      desc: plan.label,
    }));
  }

  async createOrder(
    userId: number,
    planType: string,
    ip = '127.0.0.1',
    payType: 'h5' | 'native' = 'h5',
  ) {
    await this.cleanupExpiredPending();
    const plan = await this.plans.get(planType);
    if (!plan || !plan.enabled) throw new BadRequestException('套餐不存在');

    const gatewayOn = await this.gateway.configured();
    const wechatOn = await this.wechat.configured();
    if (!gatewayOn && !wechatOn) {
      throw new BadRequestException('请先在后台开启并配置「支付网关」或「微信支付」');
    }

    const channel = gatewayOn ? 'gateway' : 'wechat';
    const order = await this.prisma.order.create({
      data: {
        userId,
        planType,
        amount: plan.amount,
        days: plan.days,
        payStatus: 'pending',
        channel,
      },
    });

    if (gatewayOn) {
      // App 默认 H5；网页扫码传 native，返回 codeUrl 供前端画二维码
      const pay = await this.gateway.createPayment(order, ip, payType === 'native' ? 'native' : 'h5');
      if (!pay) {
        return { order, pay: { channel: 'gateway', error: '支付网关未正确返回' } };
      }
      return { order, pay };
    }

    const pay = await this.wechat.createNative(order, ip);
    if (!pay) {
      return { order, pay: { channel: 'wechat', error: '微信支付未正确返回，请检查商户配置' } };
    }
    return { order, pay };
  }

  async handleWechatNotify(xml: string) {
    const parsed = await this.wechat.parseNotify(xml);
    if (!parsed.ok || !parsed.orderId) {
      return '<xml><return_code><![CDATA[FAIL]]></return_code><return_msg><![CDATA[sign error]]></return_msg></xml>';
    }
    await this.mockPaySuccess(parsed.orderId);
    return '<xml><return_code><![CDATA[SUCCESS]]></return_code><return_msg><![CDATA[OK]]></return_msg></xml>';
  }

  async handleGatewayNotify(
    headers: Record<string, string | string[] | undefined>,
    rawBody: string,
    path: string,
    body: any,
  ) {
    const signed = await this.gateway.verifyNotifyHeaders(headers, rawBody, path);
    if (!signed.ok) {
      throw new UnauthorizedException(signed.message);
    }
    const event = String(body?.event || '');
    const outTradeNo = String(body?.out_trade_no || '');
    if (event !== 'payment.success' || !outTradeNo) {
      return { ok: false, message: 'ignored' };
    }
    const orderId = this.gateway.parseOutTradeNo(outTradeNo);
    if (!orderId) return { ok: false, message: 'bad out_trade_no' };
    const amountFen = Number(body?.amount || 0);
    const order = await this.prisma.order.findUnique({ where: { id: orderId } });
    if (!order) return { ok: false, message: 'order not found' };
    const expectFen = Math.round(Number(order.amount) * 100);
    if (amountFen > 0 && amountFen !== expectFen) {
      return { ok: false, message: 'amount mismatch' };
    }
    await this.mockPaySuccess(orderId);
    return { ok: true };
  }

  /** 仅 ALLOW_MOCK_PAY=true 时开放；必须是本人订单。正式发货仍走网关/微信回调。 */
  async mockPaySuccessForDev(userId: number, orderId: number) {
    if (String(process.env.ALLOW_MOCK_PAY || '').toLowerCase() !== 'true') {
      throw new ForbiddenException('模拟支付已关闭');
    }
    const order = await this.prisma.order.findUnique({ where: { id: orderId } });
    if (!order) throw new NotFoundException('订单不存在');
    if (order.userId !== userId) {
      throw new ForbiddenException('无权操作该订单');
    }
    return this.mockPaySuccess(orderId);
  }

  async mockPaySuccess(orderId: number) {
    const order = await this.prisma.order.findUnique({ where: { id: orderId } });
    if (!order) throw new NotFoundException('订单不存在');
    if (order.payStatus === 'paid') {
      return { order, tip: '订单已支付' };
    }

    const plan = await this.plans.get(order.planType);
    const now = new Date();
    await this.prisma.$transaction(async (tx) => {
      await tx.order.update({
        where: { id: orderId },
        data: { payStatus: 'paid', paidAt: now },
      });

      const user = await tx.user.findUniqueOrThrow({ where: { id: order.userId } });
      const rate = Math.max(user.affiliateRate, 0.3);

      if (plan?.kind === 'quota' && plan.quota > 0) {
        const days = order.days > 0 ? order.days : plan.days || 0;
        const data: {
          downloadQuota: { increment: number };
          affiliateRate: number;
          quotaExpireAt?: Date;
        } = {
          downloadQuota: { increment: plan.quota },
          affiliateRate: rate,
        };
        // 次数卡有效期：自然月顺延（如 pack30 = 1 个月）
        if (days > 0 || planMonths(order.planType, days) != null) {
          const base =
            user.quotaExpireAt && user.quotaExpireAt > now ? user.quotaExpireAt : now;
          data.quotaExpireAt = addPlanDuration(base, days, order.planType);
        }
        await tx.user.update({
          where: { id: user.id },
          data,
        });
      } else {
        const days = order.days > 0 ? order.days : plan?.days || 0;
        const base = user.vipExpireAt && user.vipExpireAt > now ? user.vipExpireAt : now;
        const expire = addPlanDuration(base, days, order.planType);
        await tx.user.update({
          where: { id: user.id },
          data: {
            isVip: true,
            vipExpireAt: expire,
            vipPlanType: order.planType,
            affiliateRate: rate,
          },
        });
      }

      if (user.inviterId) {
        const inviter = await tx.user.findUnique({ where: { id: user.inviterId } });
        if (inviter) {
          const commissionAmount = Number((order.amount * inviter.affiliateRate).toFixed(2));
          await tx.commission.create({
            data: {
              inviterId: inviter.id,
              inviteeId: user.id,
              orderId: order.id,
              amount: commissionAmount,
              rate: inviter.affiliateRate,
              status: 'settled',
              settledAt: now,
            },
          });
          await tx.user.update({
            where: { id: inviter.id },
            data: { commissionBalance: { increment: commissionAmount } },
          });
        }
      }
    });

    const updated = await this.prisma.order.findUniqueOrThrow({ where: { id: orderId } });
    const months = plan ? planMonths(order.planType, plan.days) : null;
    const tip =
      plan?.kind === 'quota'
        ? months
          ? `支付成功，已到账 ${plan.quota} 次，有效期 ${months} 个月`
          : `支付成功，已到账 ${plan.quota} 次`
        : months
          ? `支付成功，会员已开通（${months} 个月）`
          : '支付成功，会员已开通';
    return { order: updated, tip };
  }

  async status(userId: number, orderId: number) {
    await this.cleanupExpiredPending();
    const order = await this.prisma.order.findUnique({ where: { id: orderId } });
    if (!order || order.userId !== userId) throw new NotFoundException('订单不存在');
    return { id: order.id, payStatus: order.payStatus, planType: order.planType, amount: order.amount };
  }

  /** 小程序虚拟支付下单：生成 outTradeNo + signData + 双签名 */
  async createVirtualOrder(userId: number, type: MpPropPlan, wxLoginCode: string) {
    await this.cleanupExpiredPending();
    if (!(await this.mp.virtualPayConfigured())) {
      throw new BadRequestException('虚拟支付暂未开放，请稍后再试或使用卡密兑换');
    }
    const prop = await this.mp.getProp(type);
    if (!prop) throw new BadRequestException('套餐不存在或未配置道具');

    const code = String(wxLoginCode || '').trim();
    if (!code) throw new BadRequestException('缺少登录凭证，请重试');
    const session = await this.mp.code2Session(code);
    if (!session.openid || !session.sessionKey) {
      throw new BadRequestException('微信登录凭证无效，请重试');
    }

    // 同步 openid，方便查单发货（已有不同 openid 时不覆盖，避免唯一约束冲突）
    const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
    if (!user.wxOpenId) {
      try {
        await this.prisma.user.update({
          where: { id: userId },
          data: { wxOpenId: session.openid },
        });
      } catch (e: any) {
        this.logger.warn(`bind wxOpenId skipped: ${e?.message || e}`);
      }
    }

    const outTradeNo = `MP${Date.now()}${randomBytes(3).toString('hex')}`.slice(0, 32);
    const order = await this.prisma.order.create({
      data: {
        userId,
        planType: type,
        amount: prop.price,
        days: prop.days,
        payStatus: 'pending',
        channel: 'mp_virtual',
        outTradeNo,
      },
    });

    const offerId = await this.mp.getOfferId();
    const env = await this.mp.getVirtualEnv();
    const signPayload = {
      offerId,
      buyQuantity: 1,
      env,
      currencyType: 'CNY',
      productId: prop.productId,
      goodsPrice: prop.goodsPriceFen,
      outTradeNo,
      attach: `uid=${userId}&oid=${order.id}&type=${type}`,
    };
    const signData = JSON.stringify(signPayload);
    const paySig = await this.mp.calcPaySig('requestVirtualPayment', signData);
    const signature = this.mp.calcUserSignature(session.sessionKey, signData);

    return {
      order_no: outTradeNo,
      order_id: order.id,
      pay_params: {
        signData,
        paySig,
        signature,
        mode: 'short_series_goods',
      },
    };
  }

  /** 小程序查单：本地已付则直接返回；否则调微信 query_order 补发货 */
  async queryVirtualOrder(userId: number, orderNo: string) {
    const outTradeNo = String(orderNo || '').trim();
    if (!outTradeNo) throw new BadRequestException('缺少订单号');
    const order = await this.prisma.order.findFirst({ where: { outTradeNo } });
    if (!order || order.userId !== userId) throw new NotFoundException('订单不存在');

    if (order.payStatus === 'paid') {
      return { status: 'paid', delivered: true, order_no: outTradeNo, plan_type: order.planType };
    }

    const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
    if (!user.wxOpenId) {
      return { status: order.payStatus, delivered: false, order_no: outTradeNo };
    }

    try {
      const wx = await this.mp.queryVirtualOrder(user.wxOpenId, outTradeNo);
      const paid = this.isWxVirtualPaid(wx);
      if (paid) {
        const wxOrderId = this.extractWxOrderId(wx);
        await this.deliverVirtualOrder(order.id, wxOrderId);
        return { status: 'paid', delivered: true, order_no: outTradeNo, plan_type: order.planType };
      }
    } catch (e: any) {
      this.logger.warn(`virtual query failed: ${e?.message || e}`);
    }
    return { status: order.payStatus, delivered: false, order_no: outTradeNo };
  }

  async statusByOutTradeNo(userId: number, orderNo: string) {
    return this.queryVirtualOrder(userId, orderNo);
  }

  /** 发货推送 / 查单补发：幂等开通会员 */
  async deliverVirtualOrder(orderId: number, wxOrderId?: string | null) {
    const order = await this.prisma.order.findUnique({ where: { id: orderId } });
    if (!order) throw new NotFoundException('订单不存在');
    if (order.payStatus === 'paid') {
      if (wxOrderId && !order.wxOrderId) {
        await this.prisma.order.update({
          where: { id: orderId },
          data: { wxOrderId },
        });
      }
      return { order, tip: '订单已支付' };
    }
    if (wxOrderId) {
      await this.prisma.order.update({
        where: { id: orderId },
        data: { wxOrderId },
      });
    }
    return this.mockPaySuccess(orderId);
  }

  async deliverByOutTradeNo(outTradeNo: string, wxOrderId?: string | null) {
    const order = await this.prisma.order.findFirst({ where: { outTradeNo } });
    if (!order) {
      this.logger.warn(`deliver: order not found ${outTradeNo}`);
      return { ok: false, message: 'order not found' };
    }
    await this.deliverVirtualOrder(order.id, wxOrderId);
    return { ok: true };
  }

  private isWxVirtualPaid(wx: any): boolean {
    if (!wx || typeof wx !== 'object') return false;
    if (Number(wx.errcode || 0) !== 0) return false;
    const order = wx.order || {};
    const status = order.status ?? order.order_state ?? wx.status ?? wx.order_state;
    const n = Number(status);
    // 米大师常见：0 未支付，1 已支付；部分文档用 2 表示支付成功
    if (n === 1 || n === 2) return true;
    const s = String(status ?? '').toLowerCase();
    if (s === 'paid' || s.includes('success')) return true;
    if (order.paid || wx.paid) return true;
    if ((order.wx_order_id || wx.wx_order_id) && Number(order.pay_amount || wx.pay_amount || 0) > 0) {
      return true;
    }
    return false;
  }

  private extractWxOrderId(wx: any): string | null {
    const id =
      wx?.order?.wx_order_id ||
      wx?.wx_order_id ||
      wx?.WeChatPayInfo?.MchOrderNo ||
      wx?.order?.wechat_pay_info?.mch_order_no ||
      '';
    return id ? String(id) : null;
  }
}
