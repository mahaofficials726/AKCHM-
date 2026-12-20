import { Global, Module } from '@nestjs/common';
import { ExportService } from './export.service';
import { IdService } from './ids.service';
import { MemberReadService } from './member-read.service';
import { RegistrationService } from './registration.service';
import { ReviewService } from './review.service';

@Global()
@Module({
  providers: [IdService, ReviewService, RegistrationService, ExportService, MemberReadService],
  exports: [IdService, ReviewService, RegistrationService, ExportService, MemberReadService],
})
export class DomainModule {}
