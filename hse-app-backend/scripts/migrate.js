const pool = require('../config/database');
const fs = require('fs');
const path = require('path');

const migrate = async () => {
  try {
    const schema = fs.readFileSync(path.join(__dirname, '../database/schema.sql'), 'utf-8');
    const statements = schema.split(';').filter(stmt => stmt.trim());

    for (const statement of statements) {
      if (statement.trim()) {
        await pool.query(statement);
      }
    }

    console.log('Database migration completed successfully');
    process.exit(0);
  } catch (error) {
    console.error('Migration error:', error);
    process.exit(1);
  }
};

migrate();
