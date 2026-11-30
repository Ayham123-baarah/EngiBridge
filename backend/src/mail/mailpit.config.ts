// Local SMTP capture is explicitly opt-in and forbidden outside development.
export function selectMailProvider(env: NodeJS.ProcessEnv = process.env): 'gmail' | 'mailpit' {
  const provider = env.MAIL_PROVIDER ?? 'gmail';
  if (provider === 'gmail') return provider;
  if (provider === 'mailpit' && env.NODE_ENV === 'development') return provider;
  throw new Error('Invalid mail provider or local mail requested outside development');
}

export function mailpitOptions(env: NodeJS.ProcessEnv = process.env) {
  if (selectMailProvider(env) !== 'mailpit') {
    throw new Error('Local SMTP capture is not enabled');
  }
  // Fixed loopback destination: no external SMTP relay or credentials.
  return {
    host: '127.0.0.1',
    port: 1025,
    secure: false,
    ignoreTLS: true,
    connectionTimeout: 5000,
    greetingTimeout: 5000,
    socketTimeout: 10000,
    logger: false,
    debug: false,
  };
}
