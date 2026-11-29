const { Pool } = require('pg');
require('dotenv').config();

// Explicit DB_SSL wins (Fly internal Postgres has no TLS -> DB_SSL=false);
// otherwise default to SSL in production.
const useSSL =
  process.env.DB_SSL !== undefined
    ? process.env.DB_SSL === 'true'
    : process.env.NODE_ENV === 'production';

const sslConfig = useSSL
  ? {
      rejectUnauthorized:
        process.env.DB_SSL_REJECT_UNAUTHORIZED === 'true',
    }
  : false;

const basePoolConfig = {
  max: Number(process.env.DB_POOL_MAX || 20),
  idleTimeoutMillis: Number(process.env.DB_IDLE_TIMEOUT_MS || 30000),
  connectionTimeoutMillis: Number(process.env.DB_CONN_TIMEOUT_MS || 10000),
  ssl: sslConfig,
};

const poolConfig = process.env.DATABASE_URL
  ? {
      connectionString: process.env.DATABASE_URL,
      ...basePoolConfig,
    }
  : {
      host: process.env.DB_HOST,
      port: Number(process.env.DB_PORT || 5432),
      database: process.env.DB_NAME,
      user: process.env.DB_USER,
      password: process.env.DB_PASSWORD,
      ...basePoolConfig,
    };

const pool = new Pool(poolConfig);

pool.on('error', (err) => {
  console.error('Unexpected error on idle client', err);
});

module.exports = pool;
