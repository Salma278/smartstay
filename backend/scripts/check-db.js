const mysql = require('mysql2/promise');

(async () => {
  try {
    const conn = await mysql.createConnection({
      host: 'localhost',
      user: 'root',
      password: 'root123',
      database: 'my_coworking',
    });

    const [rows] = await conn.execute("SHOW TABLES LIKE '%user%'");
    console.log(rows);
    await conn.end();
  } catch (err) {
    console.error(err);
    process.exit(1);
  }
})();
