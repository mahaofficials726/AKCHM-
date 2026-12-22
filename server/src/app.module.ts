import { Controller, Get, Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { ThrottlerModule } from '@nestjs/throttler';
import helmet from 'helmet';
import { AuditModule } from './common/audit.service';
import { AuthService, PermissionGuard, Public } from './common/auth';
import { config } from './common/config';
import { AllExceptionsFilter } from './common/exception.filter';
import { PrismaModule } from './common/prisma.service';
import { validationPipe } from './common/validation';
import { DomainModule } from './domain/domain.module';
import { ApprovalsController } from './modules/approvals/approvals.controller';
import { ContentController } from './modules/content/content.controller';
import { DashboardController } from './modules/dashboard/dashboard.controller';
import { FamiliesController } from './modules/families/families.controller';
import { FilesController, UploadsController } from './modules/files/files.controller';
import { LookupsController } from './modules/lookups/lookups.controller';
import { MembersController } from './modules/members/members.controller';
import { PublicController } from './modules/public/public.controller';
import { RegistrationsController } from './modules/registrations/registrations.controller';
import { AnalyticsController } from './modules/reports/analytics.controller';
import { ReportsController } from './modules/reports/reports.controller';
import { ReportsService } from './modules/reports/reports.service';
import { FamiliesService } from './modules/families/families.service';
import { AdminsController } from './modules/roles/admins.controller';
import { AuditLogsController } from './modules/roles/audit.controller';
import { RolesController } from './modules/roles/roles.controller';
import { LocationsController } from './modules/settings/locations.controller';
import { SettingsController } from './modules/settings/settings.controller';
import { AuthController } from './modules/auth/auth.controller';
import { MemberAppController } from './modules/member-app/member-app.controller';
import { SupportController } from './modules/support/support.controller';

@Controller('health')
class HealthController {
  @Public() @Get() health() { return { ok: true }; }
}

@Module({
  imports: [
    PrismaModule, AuditModule, DomainModule,
    JwtModule.register({ secret: config.jwtSecret }),
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 1000 }]),
  ],
  controllers: [
    HealthController, AuthController, LookupsController, DashboardController, ApprovalsController, MembersController,
    RegistrationsController, FamiliesController, AnalyticsController, ReportsController, RolesController, AdminsController, AuditLogsController,
    SettingsController, LocationsController, PublicController, FilesController, UploadsController, MemberAppController, ContentController, SupportController,
  ],
  providers: [
    AuthService, ReportsService, FamiliesService,
    { provide: APP_GUARD, useClass: PermissionGuard },
    { provide: APP_FILTER, useClass: AllExceptionsFilter },
  ],
})
export class AppModule {}

export function configureApp(app: NestExpressApplication) {
  app.setGlobalPrefix('api/v1');
  app.set('trust proxy', 'loopback');
  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
  app.enableCors({ origin: config.corsOrigins, credentials: true, exposedHeaders: ['Content-Disposition'] });
  app.useGlobalPipes(validationPipe);
  app.useBodyParser('json', { limit: '2mb' });
}
