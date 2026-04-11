'use strict';

module.exports = {
  register(/* { strapi } */) {},

  async bootstrap({ strapi }) {
    try {
      const existingUser = await strapi.db.query('plugin::users-permissions.user').findOne({
        where: { email: 'admin@gmail.com' },
      });

      if (existingUser) {
        console.log('User already exists');
        return;
      }

      const role = await strapi.db.query('plugin::users-permissions.role').findOne({
        where: { type: 'authenticated' },
      });

      if (!role) {
        console.log('Authenticated role not found');
        return;
      }

      await strapi.plugin('users-permissions').service('user').add({
        username: 'admin',
        email: 'admin@gmail.com',
        password: 'admin1234',
        role: role.id,
        confirmed: true,
        blocked: false,
        user_role: 'admin',
      });

      console.log('Admin user created');
    } catch (error) {
      console.error('Bootstrap error:', error);
    }
  },

  destroy(/* { strapi } */) {},
};