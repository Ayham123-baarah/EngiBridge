import { PrismaService } from '../prisma/prisma.service.js';
import { audited } from '../admin/admin-audit.js';
import {
  Body, Controller, Delete, Get, Param, ParseIntPipe, Patch,
  Post, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CatalogService } from './catalog.service.js';
import { CreateComponentDto, UpdateComponentDto } from './dto/component.dto.js';
import { CreateCategoryDto, CreateSubcategoryDto, UpdateCategoryDto, UpdateSubcategoryDto } from './dto/category.dto.js';

type SecuredRequest = Request & { user: { sub: string; role: string } };

@Controller('catalog')
export class CatalogController {
  constructor(private readonly catalog: CatalogService, private readonly prisma: PrismaService) {}

  @Get('categories')
  async categories() { return { items: await this.catalog.categories() }; }

  @Get('subcategories')
  async subcategories() { return { items: await this.catalog.subcategories() }; }

  @Get('components')
  async components() { return { items: await this.catalog.components() }; }

  @Get('components/:id')
  component(@Param('id') id: string) { return this.catalog.component(id); }

  @UseGuards(JwtAuthGuard)
  @Post('categories')
  createCategory(@Req() req: SecuredRequest, @Body() body: CreateCategoryDto) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'category.created', tx => new CatalogService(tx).createCategory(body.name, body.sortOrder), body.name);
  }

  @UseGuards(JwtAuthGuard)
  @Post('subcategories')
  createSubcategory(@Req() req: SecuredRequest, @Body() body: CreateSubcategoryDto) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'subcategory.created', tx => new CatalogService(tx).createSubcategory(body.name, body.categoryId), body.name);
  }

  @UseGuards(JwtAuthGuard)
  @Patch('categories/:id')
  updateCategory(@Req() req: SecuredRequest,
    @Param('id', ParseIntPipe) id: number, @Body() body: UpdateCategoryDto) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'category.updated', tx => new CatalogService(tx).updateCategory(id, body.name, body.sortOrder), body.name ?? '');
  }

  @UseGuards(JwtAuthGuard)
  @Delete('categories/:id')
  deleteCategory(@Req() req: SecuredRequest,
    @Param('id', ParseIntPipe) id: number) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'category.deleted', tx => new CatalogService(tx).deleteCategory(id), '');
  }

  @UseGuards(JwtAuthGuard)
  @Patch('subcategories/:id')
  updateSubcategory(@Req() req: SecuredRequest,
    @Param('id', ParseIntPipe) id: number, @Body() body: UpdateSubcategoryDto) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'subcategory.updated', tx => new CatalogService(tx).updateSubcategory(id, body.name ?? ''), body.name ?? '');
  }

  @UseGuards(JwtAuthGuard)
  @Delete('subcategories/:id')
  deleteSubcategory(@Req() req: SecuredRequest,
    @Param('id', ParseIntPipe) id: number) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'subcategory.deleted', tx => new CatalogService(tx).deleteSubcategory(id), '');
  }

  @UseGuards(JwtAuthGuard)
  @Post('components')
  create(@Req() req: SecuredRequest, @Body() body: CreateComponentDto) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'component.created', tx => new CatalogService(tx).createComponent(body), body.name);
  }

  @UseGuards(JwtAuthGuard)
  @Patch('components/:id')
  update(@Req() req: SecuredRequest, @Param('id') id: string,
    @Body() body: UpdateComponentDto) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'component.updated', tx => new CatalogService(tx).updateComponent(id, body), body.name ?? '');
  }

  @UseGuards(JwtAuthGuard)
  @Delete('components/:id')
  remove(@Req() req: SecuredRequest, @Param('id') id: string) {
    this.catalog.requireEditor(req.user.role);
    return audited(this.prisma, req.user, 'component.deleted', tx => new CatalogService(tx).removeComponent(id), '');
  }
}
