module.exports = {
  routes: [
    {
      method: "GET",
      path: "/reviews/my-reviews",
      handler: "review.getMyReviews",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/reviews",
      handler: "review.find",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/reviews/:id",
      handler: "review.findOne",
      config: {
        auth: false,
      },
    },
    {
      method: "POST",
      path: "/reviews",
      handler: "review.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "PUT",
      path: "/reviews/:id",
      handler: "review.update",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "DELETE",
      path: "/reviews/:id",
      handler: "review.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
  ],
};