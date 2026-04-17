const fetch = global.fetch || require('node-fetch');
(async () => {
  const url = 'http://localhost:1337/api/auth/login';
  const body = { identifier: process.env.STUDENT_EMAIL || 'test@example.com', password: process.env.STUDENT_PASSWORD || 'Password123!' };
  console.log('login body', body);
  const login = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  const loginText = await login.text();
  console.log('login status', login.status, login.statusText, loginText);
  let loginData;
  try {
    loginData = JSON.parse(loginText);
  } catch (e) {
    loginData = loginText;
  }
  console.log('loginData', loginData);
  if (loginData?.jwt) {
    const me = await fetch('http://localhost:1337/api/auth/me', { method: 'GET', headers: { Authorization: `Bearer ${loginData.jwt}` } });
    const meText = await me.text();
    console.log('me status', me.status, me.statusText, meText);
  }
})();
