import { SetMetadata } from '@nestjs/common';

// Explicit exceptions for authenticated accounts awaiting verification.
export const ALLOW_UNVERIFIED_EMAIL = 'engibridge:allow-unverified-email';
export const AllowUnverifiedEmail = () => SetMetadata(ALLOW_UNVERIFIED_EMAIL, true);
