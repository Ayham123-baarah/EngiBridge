
import {
  BadRequestException,
  ConflictException,
  NotFoundException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Prisma, Role } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { RegisterDto } from './dto/register.dto.js';
import { LoginDto } from './dto/login.dto.js';
import { SellerContactDto } from './dto/seller-contact.dto.js';
import { UpdateProfileDto } from './dto/update-profile.dto.js';
import { ChangePasswordDto } from './dto/change-password.dto.js';
import * as argon2 from 'argon2';
import { normalizeUsername, usernameCandidate } from './member-identity.js';

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
  ) {}

  private readonly publicUserSelect = {
    id: true,
    name: true,
    email: true,
    role: true,
  } as const;

  async getProfile(id: string) {
    const user = await this.prisma.user.findUnique({
      where: { id },
      select: this.publicUserSelect,
    });
    if (!user) throw new NotFoundException('Account no longer exists');
    return user;
  }

  async updateProfile(id: string, data: UpdateProfileDto) {
    const name = data.name.trim();
    if (Array.from(name).length < 2 || Array.from(name).length > 80) {
      throw new BadRequestException('Name must be 2-80 characters');
    }
    return this.prisma.user.update({
      where: { id },
      data: { name },
      select: this.publicUserSelect,
    });
  }

  async getContact(id: string) {
    const user = await this.prisma.user.findUnique({
      where: { id }, select: { whatsappNumber: true, shareWhatsapp: true },
    });
    if (!user) throw new NotFoundException('Account no longer exists');
    return user;
  }

  async updateContact(id: string, body: SellerContactDto) {
    if (body.shareWhatsapp && !body.whatsappNumber) {
      throw new BadRequestException('Add a WhatsApp number before sharing it');
    }
    return this.prisma.user.update({
      where: { id },
      data: { whatsappNumber: body.whatsappNumber, shareWhatsapp: body.shareWhatsapp },
      select: { whatsappNumber: true, shareWhatsapp: true },
    });
  }

  async logout(userId: string) {
    await this.prisma.user.update({
      where: { id: userId },
      data: { tokenVersion: { increment: 1 } },
    });
    return { message: 'Session revoked' };
  }

  async changePassword(userId: string, data: ChangePasswordDto) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { passwordHash: true },
    });
    if (!user) throw new NotFoundException('Account no longer exists');
    if (!await argon2.verify(user.passwordHash, data.currentPassword)) {
      throw new UnauthorizedException('Current password is incorrect');
    }
    if (data.currentPassword === data.newPassword) {
      throw new BadRequestException('New password must be different');
    }
    const passwordHash = await argon2.hash(data.newPassword, {
      type: argon2.argon2id,
    });
    await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${userId}::uuid FOR UPDATE`;
      const updated = await tx.user.updateMany({
        where: { id: userId, passwordHash: user.passwordHash, status: 'ACTIVE' },
        data: { passwordHash, tokenVersion: { increment: 1 } },
      });
      if (updated.count !== 1) throw new UnauthorizedException('Account changed. Please sign in again');
      await tx.authVerification.updateMany({
        where: { userId, purpose: 'PASSWORD_RESET', usedAt: null, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }, { isolationLevel: 'ReadCommitted' });
    return { message: 'Password changed. Please sign in again' };
  }

  // REGISTER: Create a new user account
  async register(data: RegisterDto) {
    const email = data.email.trim().toLowerCase();
    const username = data.username === undefined ? undefined : normalizeUsername(data.username);

    const existingUser = await this.prisma.user.findUnique({
      where: { email },
    });

    if (existingUser) {
      throw new ConflictException('Email already registered');
    }

    const passwordHash = await argon2.hash(data.password, {
      type: argon2.argon2id,
    });

    // Explicit handles are never changed. For automatic handles, retry a
    // unique-constraint collision with the next candidate (including races).
    for (let attempt = 0; attempt < (username === undefined ? 100 : 1); attempt++) {
      const candidate = username ?? usernameCandidate(data.name, attempt);
      try {
        const user = await this.prisma.user.create({
          data: {
            name: data.name.trim(),
            username: candidate,
            email,
            passwordHash,
            role: Role.USER,
          },
          select: {
            id: true, name: true, email: true, role: true, username: true, createdAt: true,
          },
        });
        return { message: 'Account created successfully', user };
      } catch (error) {
        if (!(error instanceof Prisma.PrismaClientKnownRequestError) || error.code !== 'P2002') {
          throw error;
        }
        if (username !== undefined) {
          throw new ConflictException('Email or username already registered');
        }
        if (await this.prisma.user.findUnique({ where: { email } })) {
          throw new ConflictException('Email already registered');
        }
      }
    }
    throw new ConflictException('Could not generate a username. Please choose one.');
  }

  async usernameAvailable(value: string) {
    if (typeof value !== 'string' || value.length > 40) {
      throw new BadRequestException('Invalid username');
    }
    const username = normalizeUsername(value);
    const existing = await this.prisma.user.findUnique({where:{username},select:{id:true}});
    return { available: !existing };
  }

  // LOGIN: Verify credentials and issue an access token
  async login(data: LoginDto) {
    const identifier = data.email.trim().toLowerCase();
    const handle = identifier.startsWith('@') ? identifier.slice(1) : identifier;
    const byEmail = !identifier.startsWith('@') && identifier.includes('@');
    const user = await this.prisma.user.findUnique({
      where: byEmail ? { email: identifier } : { username: handle },
    });

    if (!user || user.status === 'SUSPENDED') {
      throw new UnauthorizedException('Invalid email, username or password');
    }

    const passwordIsValid = await argon2.verify(
      user.passwordHash,
      data.password,
    );

    if (!passwordIsValid) {
      throw new UnauthorizedException('Invalid email, username or password');
    }

    const accessToken = await this.jwtService.signAsync({
      sub: user.id,
      role: user.role,
      v: user.tokenVersion,
    });

    return {
      message: 'Login successful',
      accessToken,
      tokenType: 'Bearer',
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        role: user.role,
      },
    };
  }
}
