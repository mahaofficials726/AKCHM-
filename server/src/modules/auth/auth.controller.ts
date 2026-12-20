import { Body, Controller, Get, HttpCode, Post, Req, UseGuards } from '@nestjs/common';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import { Transform } from 'class-transformer';
import { IsEmail, IsOptional, IsString, Matches, MaxLength, MinLength } from 'class-validator';
import type { Request } from 'express';
import { AuditService } from '../../common/audit.service';
import { Authenticated, AuthService, AuthUser, CurrentUser, Public, userDto } from '../../common/auth';
import { config } from '../../common/config';
import { hashPassword, randomToken, sha256, verifyPassword } from '../../common/crypto';
import { ApiError, invalid, unauthorized } from '../../common/errors';
import { PrismaService } from '../../common/prisma.service';

class LoginDto {
  @Transform(({ value }) => (typeof value === 'string' ? value.trim().toLowerCase() : value)) @IsEmail({}, { message: 'Enter a valid email.' }) email: string;
  @IsString() @MinLength(1, { message: 'Enter your password.' }) @MaxLength(200) password: string;
}
class RefreshDto { @IsString() @MinLength(20) refreshToken: string }
class LogoutDto { @IsOptional() @IsString() refreshToken?: string }
export class PasswordRule {
  static readonly re = /^(?=.*[A-Za-z])(?=.*\d).{8,100}$/;
  static readonly msg = 'Use at least 8 characters with letters and numbers.';
}
class ChangePasswordDto {
  @IsString() @MinLength(1) currentPassword: string;
  @IsString() @Matches(PasswordRule.re, { message: PasswordRule.msg }) newPassword: string;
}

const days = (d: number) => new Date(Date.now() + d * 86400000);

@Controller('auth')
export class AuthController {
  constructor(private prisma: PrismaService, private auth: AuthService, private audit: AuditService) {}

  private async issue(adminId: string, sid: string, refreshToken: string, ip?: string) {
    const accessToken = await this.auth.sign(adminId, sid);
    const user = await this.auth.loadUser(adminId, sid, ip);
    return { accessToken, refreshToken, expiresIn: config.accessTtlSeconds, user: userDto(user) };
  }

  @Public() @Post('login') @HttpCode(200)
  @UseGuards(ThrottlerGuard) @Throttle({ default: { limit: config.loginRateLimit, ttl: 15 * 60 * 1000 } })
  async login(@Body() body: LoginDto, @Req() req: Request) {
    const admin = await this.prisma.adminUser.findUnique({ where: { email: body.email } });
    if (!admin || !(await verifyPassword(body.password, admin.passwordHash))) {
      await this.audit.log({ type: 'SYSTEM', name: 'Admin sign-in', ip: req.ip }, 'auth.loginFailed', 'AdminUser', admin?.id, `Failed sign-in for ${body.email}`);
      throw new ApiError(401, 'INVALID_CREDENTIALS', 'The email or password is incorrect.');
    }
    if (admin.status !== 'ACTIVE') throw new ApiError(403, 'ACCOUNT_DISABLED', 'This administrator account is disabled.');
    const token = randomToken(48);
    const s = await this.prisma.adminSession.create({
      data: { adminId: admin.id, refreshHash: sha256(token), userAgent: String(req.headers['user-agent'] ?? '').slice(0, 200), ip: req.ip, expiresAt: days(config.refreshTtlDays) },
    });
    await this.prisma.adminUser.update({ where: { id: admin.id }, data: { lastLoginAt: new Date() } });
    await this.audit.log({ type: 'ADMIN', id: admin.id, name: admin.name, ip: req.ip }, 'auth.login', 'AdminUser', admin.id, 'Signed in');
    return this.issue(admin.id, s.id, token, req.ip);
  }

  @Public() @Post('refresh') @HttpCode(200)
  async refresh(@Body() body: RefreshDto, @Req() req: Request) {
    const s = await this.prisma.adminSession.findUnique({ where: { refreshHash: sha256(body.refreshToken) } });
    if (!s || s.revokedAt || s.expiresAt < new Date()) throw unauthorized('Your session has ended. Please sign in again.');
    const token = randomToken(48);
    // Rotation: the presented token's hash is replaced, so it can never be used again.
    const upd = await this.prisma.adminSession.updateMany({
      where: { id: s.id, refreshHash: s.refreshHash, revokedAt: null },
      data: { refreshHash: sha256(token), lastUsedAt: new Date(), expiresAt: days(config.refreshTtlDays) },
    });
    if (upd.count !== 1) throw unauthorized('Your session has ended. Please sign in again.');
    return this.issue(s.adminId, s.id, token, req.ip);
  }

  @Public() @Post('logout') @HttpCode(200)
  async logout(@Body() body: LogoutDto, @Req() req: Request) {
    if (body.refreshToken) {
      const s = await this.prisma.adminSession.findUnique({ where: { refreshHash: sha256(body.refreshToken) } });
      if (s && !s.revokedAt) {
        await this.prisma.adminSession.update({ where: { id: s.id }, data: { revokedAt: new Date() } });
        await this.audit.log({ type: 'ADMIN', id: s.adminId, name: 'Administrator', ip: req.ip }, 'auth.logout', 'AdminUser', s.adminId, 'Signed out');
      }
    } else if (req.headers.authorization) {
      try {
        const u = await this.auth.fromRequest(req);
        await this.prisma.adminSession.update({ where: { id: u.sid }, data: { revokedAt: new Date() } });
      } catch { /* already signed out */ }
    }
    return { ok: true };
  }

  @Authenticated() @Get('me')
  me(@CurrentUser() user: AuthUser) { return userDto(user); }

  @Authenticated() @Post('change-password') @HttpCode(200)
  async changePassword(@CurrentUser() user: AuthUser, @Body() body: ChangePasswordDto) {
    const admin = await this.prisma.adminUser.findUniqueOrThrow({ where: { id: user.id } });
    if (!(await verifyPassword(body.currentPassword, admin.passwordHash))) throw invalid({ currentPassword: 'Your current password is incorrect.' });
    await this.prisma.adminUser.update({ where: { id: user.id }, data: { passwordHash: await hashPassword(body.newPassword) } });
    await this.prisma.adminSession.updateMany({ where: { adminId: user.id, revokedAt: null, id: { not: user.sid } }, data: { revokedAt: new Date() } });
    await this.audit.log(user.actor, 'auth.changePassword', 'AdminUser', user.id, 'Changed password; other sessions signed out');
    return { ok: true };
  }
}
