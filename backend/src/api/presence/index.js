'use strict';

module.exports = {
  controllers: {
    presence: require('./controllers/presence'),
  },
  services: {
    presence: require('./services/presence'),
  },
  routes: require('./routes/presence'),
};
