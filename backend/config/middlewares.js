module.exports = [
  'strapi::logger',
  'strapi::errors',
  {
    name: 'strapi::security',
  },

  {
    name: 'strapi::cors',
    config: {
      origin: [
        'http://localhost:55810',
        'http://localhost:3000',
        'http://localhost:5173'
      ],
      headers: [
        'Content-Type',
        'Authorization',
        'Origin',
        'Accept'
      ],
      methods: [
        'GET',
        'POST',
        'PUT',
        'PATCH',
        'DELETE',
        'OPTIONS'
      ],
    },
  },

  'strapi::poweredBy',
  'strapi::query',
  'strapi::body',
  'strapi::session',
  'strapi::favicon',
  'strapi::public',
];