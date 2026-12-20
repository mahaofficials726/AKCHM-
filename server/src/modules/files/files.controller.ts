import { Controller, Get, Param, Post, Res, UploadedFile, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { existsSync } from 'node:fs';
import * as path from 'node:path';
import { Public, RequireAnyPermission } from '../../common/auth';
import { config } from '../../common/config';
import { notFound } from '../../common/errors';
import { checkImage, fileUrl, store } from '../../common/files';

const SAFE = /^[A-Za-z0-9_-]+\.(png|jpg|webp|svg)$/;
const TYPES: Record<string, string> = { png: 'image/png', jpg: 'image/jpeg', webp: 'image/webp', svg: 'image/svg+xml' };

function send(res: Response, dir: string, name: string) {
  if (!SAFE.test(name)) throw notFound('File');
  const p = path.join(config.storageDir, dir, name);
  if (!existsSync(p)) throw notFound('File');
  res.setHeader('Content-Type', TYPES[name.split('.').pop()!]);
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Content-Security-Policy', "default-src 'none'; style-src 'unsafe-inline'; sandbox");
  res.setHeader('Cache-Control', dir === 'public' ? 'public, max-age=300' : 'private, max-age=300');
  res.sendFile(p);
}

@Controller('files')
export class FilesController {
  @Public() @Get('public/:name')
  pub(@Param('name') name: string, @Res() res: Response) { send(res, 'public', name); }

  @Get('photos/:name') @RequireAnyPermission('members.read', 'registrations.read', 'approvals.read', 'families.read')
  photo(@Param('name') name: string, @Res() res: Response) { send(res, 'photos', name); }
}

@Controller('uploads')
export class UploadsController {
  @Post('photo') @RequireAnyPermission('registrations.create', 'members.update')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: config.maxUploadBytes + 1 } }))
  photo(@UploadedFile() file: Express.Multer.File) {
    const kind = checkImage(file, ['jpg', 'png', 'webp']);
    const key = store('photos', file.buffer, kind);
    return { key, url: fileUrl('photos', key) };
  }
}
