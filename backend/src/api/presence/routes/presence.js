module.exports = {
  routes: [
    {
      method: 'POST',
      path: '/presence/heartbeat',
      handler: 'presence.heartbeat',
      config: {
        auth: false,
        policies: ['global::authMiddleware'],
      },
    },
    {
      method: 'GET',
      path: '/presence/:userId',
      handler: 'presence.getPresence',
      config: {
        auth: false,
      },
    },
    {
      method: 'POST',
      path: '/presence/batch',
      handler: 'presence.getPresenceMultiple',
      config: {
        auth: false,
      },
    },
    {
      method: 'POST',
      path: '/presence/offline',
      handler: 'presence.setOffline',
      config: {
        auth: false,
        policies: ['global::authMiddleware'],
      },
    },
  ],
};
