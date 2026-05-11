module.exports = [
  'strapi::logger',
  'strapi::errors',
  {
    name: 'strapi::security',
  },

  {
    name: 'strapi::cors',
    config: {
      origin: '*',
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
  {
    name: 'strapi::body',
    config: {
      jsonLimit: '50mb',
      formLimit: '50mb',
      textLimit: '50mb',
      includeUnparsed: true,
      formidable: {
        maxFileSize: 50 * 1024 * 1024,
      },
    },
  },
  'strapi::session',
  'strapi::favicon',
  'strapi::public',
];
