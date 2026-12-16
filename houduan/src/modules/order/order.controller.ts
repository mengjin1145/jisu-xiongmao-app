import { Body, Controller, Get, Param, ParseIntPipe, Post, Query, Req, Res, UnauthorizedException, UseGuards } from '@nestjs/common';
import type { Request, Response } from 'express';
import { SkipThrottle } from '@nestjs/throttler';
import { OrderService } from './order.service';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { CreateOrderDto, MockPayDto, VirtualCreateDto, VirtualQueryDto } from './dto';

@Controller()
export class OrderController {
  constructor(private order: OrderService) {}

  @Get('plans')
  plans() {
    return this.order.listPlans();
  }

  @Post('order/create')
  @UseGuards(JwtAuthGuard)
  create(@CurrentUser('id') userId: number, @Body() dto: CreateOrderDto, @Req() req: Request) {
    const ip = (req.headers['x-forwarded-for'] as string)?.split(',')[0] || req.ip || '127.0.0.1';
    return this.order.createOrder(userId, dto.planType, ip, dto.payType || 'h5');
  }

  @Get('order/:id')
  @UseGuards(JwtAuthGuard)
  status(@CurrentUser('id') userId: number, @Param('id', ParseIntPipe) id: number) {
    return this.order.status(userId, id);
  }

  /** 小程序：POST /payment/virtual-create */
  @Post('payment/virtual-create')
  @UseGuards(JwtAuthGuard)
  virtualCreate(@CurrentUser('id') userId: number, @Body() dto: VirtualCreateDto) {
    return this.order.createVirtualOrder(userId, dto.type, dto.code);
  }

  /** 小程序：POST /payment/virtual-query */
  @Post('payment/virtual-query')
  @UseGuards(JwtAuthGuard)
  virtualQuery(@CurrentUser('id') userId: number, @Body() dto: VirtualQueryDto) {
    return this.order.queryVirtualOrder(userId, dto.order_no || dto.orderNo || '');
  }

  /** 小程序：GET /payment/status?order_no= */
  @Get('payment/status')
  @UseGuards(JwtAuthGuard)
  paymentStatus(@CurrentUser('id') userId: number, @Query('order_no') orderNo?: string) {
    return this.order.statusByOutTradeNo(userId, orderNo || '');
  }

  /**
   * 仅本地/联调：需环境变量 ALLOW_MOCK_PAY=true。
   * 线上必须关闭，否则登录用户可把未付款订单直接标成已付。
   */
  @Post('pay/mock-success')
  @UseGuards(JwtAuthGuard)
  mockPay(@CurrentUser('id') userId: number, @Body() dto: MockPayDto) {
    return this.order.mockPaySuccessForDev(userId, dto.orderId);
  }

  @SkipThrottle()
  @Post('pay/wechat-notify')
  async wechatNotify(@Req() req: Request, @Res() res: Response) {
    const xml = await this.order.handleWechatNotify(String(req.body || ''));
    res.status(200).type('application/xml').send(xml);
  }

  @SkipThrottle()
  @Post('pay/gateway-notify')
  async gatewayNotify(@Req() req: Request) {
    const rawBody = String((req as any).rawBody ?? '');
    if (!rawBody) {
      throw new UnauthorizedException('缺少原始请求体');
    }
    const path = (req.originalUrl || '').split('?')[0] || '/api/pay/gateway-notify';
    return this.order.handleGatewayNotify(req.headers as any, rawBody, path, req.body || {});
  }
}
