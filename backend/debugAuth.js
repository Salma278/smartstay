const authMiddleware = require('./src/policies/authMiddleware');
const fakeStrapi = {
  plugins: {
    'users-permissions': {
      services: {
        jwt: {
          verify: async (token) => ({ id: 7 }),
        },
      },
    },
  },
  db: {
    query: jestQuery,
  },
};

function jestQuery() {
  return {
    findOne: async () => ({
      id: 7,
      email: 'test@example.com',
      blocked: false,
      user_role: 'student',
    }),
  };
}

const ctx = { request: { header: { authorization: 'Bearer good.token' }, headers: {} } };

authMiddleware(ctx, {}, { strapi: fakeStrapi })
  .then((result) => {
    console.log('result', result);
    console.log('state', ctx.state);
  })
  .catch((err) => {
    console.error('err', err);
    console.error(err.stack);
  });
