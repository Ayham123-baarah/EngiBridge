import {
  Body, Controller, Delete, Get, Param, Patch,
  Post, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CatalogService } from './catalog.service.js';
import { CreateComponentDto, UpdateComponentDto } from './dto/component.dto.js';
import { CreateCategoryDto, CreateSubcategoryDto } from './dto/category.dto.js';

type SecuredRequest = Request & { user: { sub: string; role: string } };

@Controller('catalog')
export class CatalogController {
  constructor(private readonly catalog: CatalogService) {}

  @Get('categories')
  categories() { return this.catalog.categories(); }

  @Get('subcategories')
  subcategories() { return this.catalog.subcategories(); }

  @Get('components')
  components() { return this.catalog.components(); }

  @Get('components/:id')
  component(@Param('id') id: string) { return this.catalog.component(id); }

  @UseGuards(JwtAuthGuard)
  @Post('categories')
  createCategory(@Req() req: SecuredRequest, @Body() body: CreateCategoryDto) {
    this.catalog.requireEditor(req.user.role);
    return this.catalog.createCategory(body.name, body.sortOrder);
  }

  @UseGuards(JwtAuthGuard)
  @Post('subcategories')
  createSubcategory(@Req() req: SecuredRequest, @Body() body: CreateSubcategoryDto) {
    this.catalog.requireEditor(req.user.role);
    return this.catalog.createSubcategory(body.name, body.categoryId);
  }

  @UseGuards(JwtAuthGuard)
  @Post('components')
  create(@Req() req: SecuredRequest, @Body() body: CreateComponentDto) {
    this.catalog.requireEditor(req.user.role);
    return this.catalog.createComponent(body);
  }

  @UseGuards(JwtAuthGuard)
  @Patch('components/:id')
  update(@Req() req: SecuredRequest, @Param('id') id: string,
    @Body() body: UpdateComponentDto) {
    this.catalog.requireEditor(req.user.role);
    return this.catalog.updateComponent(id, body);
  }

  @UseGuards(JwtAuthGuard)
  @Delete('components/:id')
  remove(@Req() req: SecuredRequest, @Param('id') id: string) {
    this.catalog.requireEditor(req.user.role);
    return this.catalog.removeComponent(id);
  }
}
