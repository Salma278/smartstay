  "use strict";

  module.exports = {
    routes: [
      {
        method: "POST",
        path: "/etudiant/register",
        handler: "etudiant.register",
        config: {
          auth: false,
        },
      },
      {
        method: "POST",
        path: "/etudiant/login",
        handler: "etudiant.login",
        config: {
          auth: false,
        },
      },

      {
        method: "GET",
        path: "/etudiant/me",
        handler: "etudiant.getMyProfile",
        config: {
          auth: false,
          policies: ["global::authMiddleware"],
        },
      },
    {
    method: "PUT",
    path: "/etudiant/me",
    handler: "etudiant.updateMyProfile",
    config: {
      auth: false,
      policies: ["global::authMiddleware", "global::userProtection" , "global::isStudent"],
    },
  },
      {
        method: "POST",
        path: "/etudiant/me/photo",
        handler: "etudiant.updateMyPhoto",
        config: {
          auth: false,
          policies: ["global::authMiddleware" , "global::isStudent"],
        },
      },
      {
        method: "DELETE", 
        path: "/etudiant/me/photo",
        handler: "etudiant.deleteMyPhoto",
        config: {
          auth: false,
          policies: ["global::authMiddleware", "global::isStudent"],
        },
      },

      {
        method: "GET",
        path: "/etudiants",
        handler: "etudiant.find",
        config: {
          auth: false,
          policies: ["global::authMiddleware", "global::isAdmin"],
        },
      },
      {
        method: "GET",
        path: "/etudiants/:id",
        handler: "etudiant.findOne",
        config: {
          auth: false,
          policies: ["global::authMiddleware", "global::isAdmin"],
        },
      },
      {
        method: "POST",
        path: "/etudiants",
        handler: "etudiant.create",
        config: {
          auth: false,
          policies: ["global::authMiddleware", "global::isAdmin"],
        },
      },
      {
        method: "PUT",
        path: "/etudiants/:id",
        handler: "etudiant.update",
        config: {
          auth: false,
          policies: ["global::authMiddleware", "global::isAdmin"],
        },
      },
      {
        method: "DELETE",
        path: "/etudiants/:id",
        handler: "etudiant.delete",
        config: {
          auth: false,
          policies: ["global::authMiddleware", "global::isAdmin"],
        },
      },
    ],
  };