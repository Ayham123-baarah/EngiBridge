import { createRequire } from 'node:module';
import { Logger } from '@nestjs/common';

// A dedicated session is necessary for LISTEN. REST polling remains the
// fallback for deployments using transaction-mode connection poolers.
interface PgListener {
  connect(): Promise<void>;
  query(sql:string): Promise<unknown>;
  end(): Promise<void>;
  on(event:'notification', handler:(event:{channel:string;payload?:string})=>void): this;
  on(event:'error', handler:(error:Error)=>void): this;
  on(event:'end', handler:()=>void): this;
}
const {Client} = createRequire(import.meta.url)('pg') as {
  Client:new (options:{connectionString:string;connectionTimeoutMillis:number})=>PgListener;
};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export class ActivityListener {
  private readonly log = new Logger(ActivityListener.name);
  private client?: PgListener;
  private retry?: ReturnType<typeof setTimeout>;
  private running = false;
  constructor(private readonly changed:(recipient:string)=>void) {}
  start() {
    if (this.running || !process.env.DATABASE_URL) return;
    this.running=true;
    void this.connect();
  }
  private async connect() {
    if (!this.running || this.client) return;
    const client = new Client({connectionString:process.env.DATABASE_URL!,connectionTimeoutMillis:5000});
    this.client=client;
    const failed=()=>{
      if (this.client!==client) return;
      this.client=undefined;
      void client.end().catch(()=>{});
      if (!this.running) return;
      this.log.warn('Activity push disconnected; polling remains available.');
      this.retry=setTimeout(()=>{this.retry=undefined;void this.connect();},10000);
      this.retry.unref();
    };
    client.on('error',failed).on('end',failed).on('notification',event=>{
      if (this.running && this.client===client && event.channel==='engi_activity' &&
          event.payload && uuid.test(event.payload)) this.changed(event.payload);
    });
    try {
      await client.connect();
      if (!this.running || this.client!==client) { await client.end(); return; }
      await client.query('LISTEN engi_activity');
    } catch { failed(); }
  }
  stop() {
    this.running=false;
    if (this.retry) clearTimeout(this.retry);
    this.retry=undefined;
    const client=this.client;
    this.client=undefined;
    if (client) void client.end().catch(()=>{});
  }
}
