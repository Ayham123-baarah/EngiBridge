import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { AccountStatus, ListingAvailability, ListingStatus, ProfilePhotoKind, Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { ListingImageUpload } from '../marketplace/listing-images.js';
import { normalizeProfileImage } from './profile-images.js';
import { memberPhotoSelect, memberSearch, normalizeUsername, presentMember } from './member-identity.js';
import { ProfileIdentityDto } from './dto/profile-identity.dto.js';

@Injectable()
export class ProfileIdentityService {
  constructor(private readonly prisma: PrismaService) {}

  private kind(value: string): ProfilePhotoKind {
    if (value === 'avatar') return ProfilePhotoKind.AVATAR;
    if (value === 'cover') return ProfilePhotoKind.COVER;
    throw new BadRequestException('Invalid photo kind');
  }

  async profile(id: string) {
    const user = await this.prisma.user.findFirst({
      where: { id, status: AccountStatus.ACTIVE },
      select: { id: true, name: true, username: true, bio: true, university: true, major: true,
        skills: true, githubUsername: true, createdAt: true,
        photos: { select: { kind: true, version: true } } },
    });
    if (!user) throw new NotFoundException('Profile unavailable');
    const { photos, ...identity } = user;
    const path = (kind: ProfilePhotoKind) => {
      const photo = photos.find(item => item.kind === kind);
      return photo ? '/profiles/' + id + '/photos/' + kind.toLowerCase() + '/' + photo.version : null;
    };
    return { ...identity, avatarUrl: path(ProfilePhotoKind.AVATAR), coverUrl: path(ProfilePhotoKind.COVER) };
  }

  async search(actorId: string, query: string) {
    const rows = await this.prisma.user.findMany({
      where: { id: { not: actorId }, status: 'ACTIVE', emailVerifiedAt: { not: null },
        ...memberSearch(query) },
      select: memberPhotoSelect, take: 20,
      orderBy: [{ username: 'asc' }, { id: 'asc' }],
    });
    return { items: rows.map(presentMember) };
  }

  async publicProfile(id: string) {
    const identity = await this.profile(id);
    const listings = await this.prisma.marketplaceListing.findMany({
      where: { sellerId: id, status: ListingStatus.APPROVED,
        availability: ListingAvailability.AVAILABLE, seller: { status: AccountStatus.ACTIVE } },
      orderBy: { createdAt: 'desc' },
      select: { id: true, title: true, priceIls: true, itemCondition: true, quantityAvailable: true,
        imageFiles: true, category: { select: { name: true } } },
    });
    return { ...identity, listings: listings.map(({ imageFiles, category, ...listing }) => ({
      ...listing, categoryName: category?.name ?? 'Student listing',
      imageUrls: imageFiles.map(name => '/marketplace/' + listing.id + '/images/' + name),
    })) };
  }

  async update(id: string, body: ProfileIdentityDto) {
    const skills = [...new Set(body.skills.map(s => s.trim()).filter(Boolean))];
    const username = body.username === undefined ? undefined : normalizeUsername(body.username);
    try {
      await this.prisma.user.update({ where: { id }, data: {
        bio: body.bio.trim(), university: body.university.trim(), major: body.major.trim(),
        skills, githubUsername: body.githubUsername,
        ...(username === undefined ? {} : { username }),
      } });
    } catch (error) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
        throw new ConflictException('This username is already taken');
      }
      throw error;
    }
    return this.profile(id);
  }

  async savePhoto(id: string, type: string, file: ListingImageUpload) {
    const kind = this.kind(type);
    const bytes = await normalizeProfileImage(file, kind === ProfilePhotoKind.AVATAR ? 'avatar' : 'cover');
    const version = randomUUID();
    await this.prisma.profilePhoto.upsert({
      where: { userId_kind: { userId: id, kind } },
      create: { userId: id, kind, version, bytes: new Uint8Array(bytes) },
      update: { version, bytes: new Uint8Array(bytes) },
    });
    return this.profile(id);
  }

  async deletePhoto(id: string, type: string) {
    const kind = this.kind(type);
    await this.prisma.profilePhoto.deleteMany({ where: { userId: id, kind } });
    return this.profile(id);
  }

  async photo(id: string, type: string, version: string) {
    const kind = this.kind(type);
    const row = await this.prisma.profilePhoto.findFirst({
      where: { userId: id, kind, version, user: { status: AccountStatus.ACTIVE } },
      select: { bytes: true },
    });
    if (!row) throw new NotFoundException('Photo unavailable');
    return Buffer.from(row.bytes);
  }

  async contact(id: string, viewerId: string) {
    const row = await this.prisma.user.findFirst({
      where: { id, status: AccountStatus.ACTIVE, listings: { some: { status: ListingStatus.APPROVED, availability: ListingAvailability.AVAILABLE } } },
      select: { name: true, shareWhatsapp: true, whatsappNumber: true },
    });
    if (!row) throw new NotFoundException('Profile unavailable');
    return { sellerName: row.name, isOwnListing: id === viewerId,
      whatsappNumber: id !== viewerId && row.shareWhatsapp ? row.whatsappNumber : null };
  }
}
