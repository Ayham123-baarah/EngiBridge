import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Role } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { CreateComponentDto, UpdateComponentDto } from './dto/component.dto.js';

@Injectable()
export class CatalogService {
  constructor(private readonly prisma: PrismaService) {}

  async categories() {
    return this.prisma.catalogCategory.findMany({
      orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }],
    });
  }

  async subcategories() {
    return this.prisma.catalogSubcategory.findMany({ orderBy: { name: 'asc' } });
  }

  async components() {
    return this.prisma.catalogComponent.findMany({ orderBy: { name: 'asc' } });
  }

  async component(id: string) {
    const result = await this.prisma.catalogComponent.findUnique({ where: { id } });
    if (!result) throw new NotFoundException('Component not found');
    return result;
  }

  async createCategory(name: string, sortOrder = 0) {
    const cleanName = name.trim();
    if (!cleanName || cleanName.length > 120) {
      throw new BadRequestException('Invalid category name');
    }
    return this.prisma.catalogCategory.create({
      data: { name: cleanName, sortOrder },
    });
  }

  async createSubcategory(name: string, categoryId: number) {
    const cleanName = name.trim();
    if (!cleanName || cleanName.length > 120) {
      throw new BadRequestException('Invalid subcategory name');
    }
    const category = await this.prisma.catalogCategory.findUnique({
      where: { id: categoryId }, select: { id: true },
    });
    if (!category) throw new BadRequestException('Category not found');
    return this.prisma.catalogSubcategory.create({
      data: { name: cleanName, categoryId },
    });
  }

  private async validateLinks(categoryId?: number | null, subcategoryId?: number | null) {
    if (subcategoryId != null) {
      const sub = await this.prisma.catalogSubcategory.findUnique({
        where: { id: subcategoryId },
        select: { id: true, categoryId: true },
      });
      if (!sub) throw new BadRequestException('Subcategory not found');
      if (categoryId == null || categoryId !== sub.categoryId) {
        throw new BadRequestException('Subcategory must belong to selected category');
      }
    }
    if (categoryId != null) {
      const category = await this.prisma.catalogCategory.findUnique({
        where: { id: categoryId }, select: { id: true },
      });
      if (!category) throw new BadRequestException('Category not found');
    }
  }

  async createComponent(body: CreateComponentDto) {
    await this.validateLinks(body.categoryId, body.subcategoryId);
    return this.prisma.catalogComponent.create({
      data: {
        id: body.id,
        name: body.name.trim(),
        categoryId: body.categoryId ?? null,
        subcategoryId: body.subcategoryId ?? null,
        priceNis: body.priceNis ?? null,
        imageUrl: body.imageUrl ?? null,
        description: body.description ?? '',
        supplierName: body.supplierName ?? '',
        supplierProductUrl: body.supplierProductUrl ?? null,
        featured: body.featured ?? false,
      },
    });
  }

  async updateComponent(id: string, body: UpdateComponentDto) {
    const old = await this.component(id);
    await this.validateLinks(body.categoryId === undefined ? old.categoryId : body.categoryId,
      body.subcategoryId === undefined ? old.subcategoryId : body.subcategoryId);
    return this.prisma.catalogComponent.update({
      where: { id },
      data: {
        ...(body.name !== undefined && { name: body.name.trim() }),
        ...(body.categoryId !== undefined && { categoryId: body.categoryId }),
        ...(body.subcategoryId !== undefined && { subcategoryId: body.subcategoryId }),
        ...(body.priceNis !== undefined && { priceNis: body.priceNis }),
        ...(body.imageUrl !== undefined && { imageUrl: body.imageUrl }),
        ...(body.description !== undefined && { description: body.description }),
        ...(body.supplierName !== undefined && { supplierName: body.supplierName }),
        ...(body.supplierProductUrl !== undefined && { supplierProductUrl: body.supplierProductUrl }),
        ...(body.featured !== undefined && { featured: body.featured }),
      },
    });
  }

  async removeComponent(id: string) {
    await this.component(id);
    return this.prisma.catalogComponent.delete({ where: { id } });
  }

  requireEditor(role: string) {
    if (role !== Role.ADMIN && role !== Role.OWNER) {
      throw new ForbiddenException('Catalog editing requires ADMIN or OWNER');
    }
  }
}
