/*
 * 
 * - Ybni requêtes DB men filters structurés (parser/intents).
 * - Yahmi men requêtes ghalta b normalisation w checks.
 * - Yrod query compatible m3a couche persistence Strapi/DB.
 */
"use strict";

/**
 * Service: Database Query Builder
 * Converts structured search criteria into Strapi database queries
 * Ensures ALL filtering happens at DB level (security + performance)
 *
 * Input: { budget: { max: 300 }, type: "studio", location: "université", ... }
 * Output: Strapi query object with $and filters, populate, orderBy
 */

/**
 * Build a Strapi query for logement (housing) filtering
 * @param {object} criteria - Parsed search criteria from query-parser
 * @param {object} userProfile - User profile for distance calculation
 * @returns {object} Strapi query object
 */
async function buildLogementQuery(criteria = {}, userProfile = {}) {
  const filters = [
    { moderationStatus: { $in: ["approved", "APPROVED"] } },
    { publicationPaymentStatus: "paid" },
  ];

  // BUDGET filter
  if (criteria.budget) {
    const budgetFilter = {};
    if (criteria.budget.max) {
      budgetFilter.$lte = criteria.budget.max;
    }
    if (criteria.budget.min) {
      budgetFilter.$gte = criteria.budget.min;
    }
    if (Object.keys(budgetFilter).length > 0) {
      filters.push({
        price: budgetFilter,
      });
    }
  }

  // HOUSING TYPE filter
  if (criteria.type) {
    filters.push({
      details: {
        $eqi: criteria.type,
      },
    });
  }

  // LOCATION filter (text search in city/address)
  if (criteria.location) {
    filters.push({
      $or: [
        {
          city: {
            $containsi: criteria.location,
          },
        },
        {
          location: {
            $containsi: criteria.location,
          },
        },
        {
          address: {
            $containsi: criteria.location,
          },
        },
      ],
    });
  }

  // DISTANCE filter (if location provided with coordinates)
  if (criteria.distance && userProfile.latitude && userProfile.longitude) {
    // Note: Strapi doesn't have built-in geo-distance, will be post-filtered
    // But we can add a rough bounding box for DB-level optimization
    const earthRadiusKm = 6371;
    const latDelta = criteria.distance / earthRadiusKm;
    const lngDelta = latDelta / Math.cos((userProfile.latitude * Math.PI) / 180);

    filters.push({
      $and: [
        {
          latitude: {
            $gte: userProfile.latitude - latDelta,
            $lte: userProfile.latitude + latDelta,
          },
        },
        {
          longitude: {
            $gte: userProfile.longitude - lngDelta,
            $lte: userProfile.longitude + lngDelta,
          },
        },
      ],
    });
  }

  // AVAILABILITY filters
  if (criteria.availableFrom) {
    filters.push({
      availableFrom: {
        $lte: new Date(criteria.availableFrom).toISOString(),
      },
    });
  }

  if (criteria.availableTo) {
    filters.push({
      availableTo: {
        $gte: new Date(criteria.availableTo).toISOString(),
      },
    });
  }

  // If availability is "now", filter by current date
  if (criteria.availability === "now") {
    const now = new Date();
    filters.push({
      availableFrom: {
        $lte: now.toISOString(),
      },
    });
  }

  // DURATION preference (if logement has duration preference)
  if (criteria.duration) {
    // Only if logement specifies a preference
    filters.push({
      durationPreference: {
        $eqi: criteria.duration,
      },
    });
  }

  // PREFERENCES filters (furnished, pets, smoking, etc.)
  if (criteria.preferences) {
    if (criteria.preferences.smoking === false) {
      filters.push({
        smokingAllowed: false,
      });
    }

    if (criteria.preferences.pets === false) {
      filters.push({
        petsAllowed: false,
      });
    }

    if (criteria.preferences.furnished === true) {
      filters.push({
        isFurnished: true,
      });
    }

    if (criteria.preferences.parking === true) {
      filters.push({
        amenities: {
          $contains: "parking",
        },
      });
    }

    if (criteria.preferences.wifi === true) {
      filters.push({
        amenities: {
          $contains: "wifi",
        },
      });
    }

    if (criteria.preferences.kitchen === true) {
      filters.push({
        amenities: {
          $contains: "kitchen",
        },
      });
    }

    if (criteria.preferences.shared === false) {
      // If user doesn't want shared, exclude colocation/chambre
      filters.push({
        $not: {
          details: {
            $in: ["colocation", "chambre"],
          },
        },
      });
    }
  }

  // BUILD STRAPI QUERY
  const strapiQuery = {
    where: filters.length > 0 ? { $and: filters } : undefined,
    populate: {
      owner: {
        fields: ["id", "username", "email", "firstName", "lastName"],
      },
      images: {
        fields: ["id", "url", "caption"],
      },
      reviews: {
        fields: ["id", "rating", "comment", "createdAt"],
      },
    },
    orderBy: {
      createdAt: "desc", // Newest first by default
    },
    limit: 50, // Max 50 results for efficient AI processing
  };

  // Remove undefined where clause
  if (!strapiQuery.where || Object.keys(strapiQuery.where).length === 0) {
    delete strapiQuery.where;
  }

  return strapiQuery;
}

/**
 * Build a Strapi query for etudiant (student) matching
 * Finds compatible roommates
 * @param {object} criteria - User preferences
 * @param {string} currentUserId - Current user's ID to exclude
 * @returns {object} Strapi query object
 */
async function buildColocationQuery(criteria = {}, currentUserId = null) {
  const filters = [];

  // Exclude current user
  if (currentUserId) {
    filters.push({
      id: {
        $ne: currentUserId,
      },
    });
  }

  // BUDGET match
  if (criteria.budget) {
    filters.push({
      budget: {
        $lte: criteria.budget.max + 100, // Allow ±100 flexibility
        $gte: criteria.budget.max - 100,
      },
    });
  }

  // LOCATION match (same city/area)
  if (criteria.location) {
    filters.push({
      preferredLocation: {
        $containsi: criteria.location,
      },
    });
  }

  // SMOKING compatibility
  if (criteria.roommates?.smoking !== undefined) {
    // Match if both have same preference or other is flexible
    filters.push({
      $or: [
        {
          smoking: criteria.roommates.smoking,
        },
        {
          smoking: null, // null = flexible
        },
      ],
    });
  }

  // GENDER preference
  if (criteria.roommates?.gender && criteria.roommates.gender !== "any") {
    filters.push({
      gender: {
        $eqi: criteria.roommates.gender,
      },
    });
  }

  // CLEANLINESS level match (±1 level)
  if (criteria.preferences?.cleanliness) {
    const cleanlinessLevels = ["low", "medium", "high"];
    const userLevel = cleanlinessLevels.indexOf(criteria.preferences.cleanliness);

    if (userLevel >= 0) {
      const compatibleLevels = cleanlinessLevels.slice(
        Math.max(0, userLevel - 1),
        Math.min(cleanlinessLevels.length, userLevel + 2)
      );

      filters.push({
        cleanliness: {
          $in: compatibleLevels,
        },
      });
    }
  }

  // LIFESTYLE match (sociable vs quiet)
  if (criteria.roommates?.type) {
    // Prefer exact match, but allow "any"
    filters.push({
      $or: [
        {
          lifestylePreference: {
            $eqi: criteria.roommates.type,
          },
        },
        {
          lifestylePreference: "any",
        },
      ],
    });
  }

  // DURATION preference
  if (criteria.duration) {
    filters.push({
      duration: {
        $eqi: criteria.duration,
      },
    });
  }

  // Build query
  const strapiQuery = {
    where: filters.length > 0 ? { $and: filters } : undefined,
    populate: {
      user: {
        fields: ["id", "email", "username"],
      },
    },
    orderBy: {
      createdAt: "desc",
    },
    limit: 20, // Fewer roommate options
  };

  // Remove undefined where
  if (!strapiQuery.where || Object.keys(strapiQuery.where).length === 0) {
    delete strapiQuery.where;
  }

  return strapiQuery;
}

/**
 * Post-filter candidates by distance (since Strapi doesn't have built-in geo-distance)
 * @param {array} candidates - Array of logements or students
 * @param {number} userLat - User latitude
 * @param {number} userLng - User longitude
 * @param {number} maxDistanceKm - Max distance in kilometers
 * @returns {array} Filtered candidates
 */
function filterByDistance(candidates, userLat, userLng, maxDistanceKm) {
  if (!userLat || !userLng || !maxDistanceKm) {
    return candidates;
  }

  return candidates.filter((candidate) => {
    if (!candidate.latitude || !candidate.longitude) {
      return true; // Include if no coordinates
    }

    const distance = calculateDistance(
      userLat,
      userLng,
      candidate.latitude,
      candidate.longitude
    );

    return distance <= maxDistanceKm;
  });
}

/**
 * Calculate distance between two coordinates using Haversine formula
 * @param {number} lat1 - First latitude
 * @param {number} lon1 - First longitude
 * @param {number} lat2 - Second latitude
 * @param {number} lon2 - Second longitude
 * @returns {number} Distance in kilometers
 */
function calculateDistance(lat1, lon1, lat2, lon2) {
  const R = 6371; // Earth's radius in km
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLon = ((lon2 - lon1) * Math.PI) / 180;

  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);

  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

/**
 * Merge multiple filter conditions intelligently
 * Used for complex searches combining multiple criteria
 */
function mergeFilters(filters) {
  if (!filters || filters.length === 0) {
    return undefined;
  }

  if (filters.length === 1) {
    return filters[0];
  }

  return {
    $and: filters,
  };
}

module.exports = {
  buildLogementQuery,
  buildColocationQuery,
  filterByDistance,
  calculateDistance,
  mergeFilters,
};
