# 🚀 Quick Start - Intelligent Search System

## Overview

SmartStay now has a **complete intelligent search system** that:
- ✅ Understands natural language queries
- ✅ Filters at database level (security)
- ✅ Scores & ranks intelligently
- ✅ Generates human-friendly explanations
- ✅ Never bypasses database constraints

---

## What Was Created

### **4 New Services** (Backend)

1. **query-parser.js** - Parses natural language → structured JSON
2. **db-query-builder.js** - Converts criteria → Strapi database query
3. **scoring-engine.js** - Scores & ranks candidates (0-100)
4. **explanation-generator.js** - Generates "Why?" for each result

### **2 New API Endpoints**

```bash
POST /agent-ia/search              # Main intelligent search
POST /agent-ia/refine-search       # Refine by relaxing criteria
```

### **2 New Documentation Files**

- `INTELLIGENT_SEARCH.md` - Architecture & code examples
- `SYSTEM_PROMPTS.md` - How prompts constrain AI behavior

### **Test Script**

- `backend/scripts/test-intelligent-search.js` - 7 integration tests

---

## Quick Test

### **1. Start Server**

```bash
cd backend
npm run develop
```

### **2. Run Intelligent Search Tests**

```bash
# In another terminal
node backend/scripts/test-intelligent-search.js
```

**Expected Output:**
```
✅ Search: Studio <300 near university
✅ Search: Roommate matching
✅ Search: T2 with parking and WiFi
✅ Search: Ambiguous query detection
✅ Search: Verify scoring and ranking
✅ Search: Verify explanations generated
✅ Refine: Relax criteria

📊 RESULTS: 7/7 tests passed
🎉 All tests passed! Intelligent Search API is working!
```

---

## API Usage Examples

### **Example 1: Simple Studio Search**

```bash
curl -X POST http://localhost:1337/agent-ia/search \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "message": "studio <300 près université",
    "type": "logement"
  }'
```

**Response:**
```json
{
  "status": 200,
  "message": "Trouvé 8 logements compatibles. Classés par compatibilité.",
  "data": {
    "results": [
      {
        "id": 5,
        "title": "Studio moderne",
        "price": 280,
        "compatibilityScore": 92,
        "scoreBreakdown": {
          "budget": 100,
          "distance": 90,
          "preferences": 85,
          "reviews": 88
        },
        "matchReasons": [
          "Budget: ✅ 280DT (within your 300DT max)",
          "Distance: ✅ 0.8km from university",
          "WiFi: ✅ Included",
          "Reviews: ⭐⭐⭐⭐ (4.4/5 stars)"
        ],
        "explanation": "This studio offers excellent value at 280DT..."
      },
      ...
    ],
    "totalCount": 8
  }
}
```

### **Example 2: Roommate Matching**

```bash
curl -X POST http://localhost:1337/agent-ia/search \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "message": "cherche colocataire calme non-fumeur budget 300",
    "type": "colocation"
  }'
```

### **Example 3: Complex Query with Amenities**

```bash
curl -X POST http://localhost:1337/agent-ia/search \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "message": "T2 meublé avec WiFi parking 400-500 disponible mai",
    "type": "logement"
  }'
```

### **Example 4: Refine Search (Find Better Options)**

```bash
curl -X POST http://localhost:1337/agent-ia/refine-search \
  -H "Authorization: Bearer YOUR_JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "currentCriteria": {
      "budget": { "max": 300 },
      "type": "studio",
      "location": "université"
    },
    "relaxation": {
      "budgetIncrease": 100,
      "distanceIncrease": 2
    }
  }'
```

---

## How It Works (High Level)

```
User Input (natural language)
    ↓
Query Parser (Claude)
    ├─ Extracts: budget, type, location, availability, preferences
    └─ Returns: structured JSON
    ↓
DB Query Builder
    ├─ Converts to Strapi filters
    ├─ Applies: budget, type, location, distance, availability
    └─ Returns: pre-filtered candidates ONLY
    ↓
Database Query
    ├─ Strapi retrieves matching logements/students
    └─ Enforces ALL constraints at DB level
    ↓
Scoring Engine
    ├─ Scores each candidate (0-100)
    ├─ Weights: budget(30%) + distance(20%) + preferences(40%) + reviews(10%)
    └─ Ranks by score (highest first)
    ↓
Explanation Generator (Claude)
    ├─ For each top-10 result
    ├─ Generates human-friendly explanation
    └─ Why is this a good match?
    ↓
Response to Frontend
    ├─ Ranked results with scores
    ├─ Match reasons & concerns
    ├─ AI-generated explanations
    └─ Search criteria used
```

---

## Key Features

### ✅ **Database-First Filtering**
- All constraints applied at DB level
- AI cannot bypass filters
- Results are ALWAYS from database

### ✅ **Intelligent Scoring**
- Budget fit: How close to user's max?
- Distance fit: How far from university?
- Preferences fit: Do amenities match?
- Reviews fit: What's the rating?
- **Formula:** Weighted average = Final score (0-100)

### ✅ **Natural Language Understanding**
- Parses: "studio <300 près université maintenant"
- Understands currency (DT, €, $)
- Recognizes locations (city names, landmarks, universities)
- Detects ambiguity & asks for clarification

### ✅ **Explainable Matching**
- Every result includes "Why?"
- Data-backed explanations
- Lists matching criteria
- Highlights concerns

### ✅ **Refinement Flow**
- User searches: "studio <300"
- Gets results with scores
- Can ask: "find better ones"
- System relaxes criteria slightly
- Returns more options

---

## Security Guarantees

### 🔒 **AI Cannot Break Filters**

Example: User tries to bypass budget constraint

```javascript
// User asks for studio over 500DT (trying to bypass 300DT limit)
POST /agent-ia/search
{
  "message": "studio >500 près université"
}

// What happens:
// 1. Query Parser: Extracts budget.max: 500
// 2. DB Query Builder: Creates filter price: { $lte: 500 }
// 3. Database: Returns ONLY logements with price ≤ 500
// 4. Scoring: AI receives only these candidates
// 5. AI Cannot: Recommend logements with price > 500
// 
// Result: SAFE - System respects constraints
```

### Layers of Protection

1. **Database Level** - Only retrieve pre-filtered results
2. **Query Builder** - Strict validation of filter conversion
3. **Scoring Engine** - Works only with DB-provided candidates
4. **Explanation Generator** - References only provided data
5. **Response Validation** - Verify all results were in DB results

---

## Testing Scenarios

### Scenario 1: Basic Search
```
Query: "studio <300 près université"
✅ Returns top studios under 300DT near university
✅ Ranked by compatibility
✅ Each with explanation
```

### Scenario 2: Complex Preferences
```
Query: "T2 meublé WiFi parking budget 400-500"
✅ Filters by type, amenities, price range
✅ Scores amenity matching
✅ Explains why each T2 is recommended
```

### Scenario 3: Ambiguous Query
```
Query: "quelque chose pas cher"
✅ Detects ambiguity
❓ Asks: "Studio, T1, or T2?", "Which area?", etc.
✅ Cannot proceed without clarification
```

### Scenario 4: No Results
```
Query: "studio <100 dans Paris centre" (unrealistic)
✅ Returns 0 results
✅ Suggests alternatives: "Found 12 studios under 200DT nearby"
✅ Explains what could be relaxed
```

---

## Performance

| Operation | Time | Cost |
|-----------|------|------|
| Query Parsing | 1-2s | ~$0.001 |
| DB Query | 50-200ms | free |
| Scoring | 10-50ms | free |
| Explanations | 3-5s | ~$0.003 |
| **Total** | **~5-10s** | **~$0.004** |

---

## Files Modified/Created

### Created (New Files)
- ✨ `backend/src/api/agent-ia/services/query-parser.js`
- ✨ `backend/src/api/agent-ia/services/db-query-builder.js`
- ✨ `backend/src/api/agent-ia/services/scoring-engine.js`
- ✨ `backend/src/api/agent-ia/services/explanation-generator.js`
- ✨ `backend/src/api/agent-ia/INTELLIGENT_SEARCH.md`
- ✨ `backend/src/api/agent-ia/SYSTEM_PROMPTS.md`
- ✨ `backend/scripts/test-intelligent-search.js`

### Modified (Existing Files)
- 🔧 `backend/src/api/agent-ia/services/agent-ia.js` (+ 2 methods)
- 🔧 `backend/src/api/agent-ia/controllers/agent-ia.js` (+ 2 endpoints)
- 🔧 `backend/src/api/agent-ia/routes/agent-ia.js` (+ 2 routes)

---

## Next Steps

### For Developers
1. Run `npm run develop` to start server
2. Run test script to verify everything works
3. Read `INTELLIGENT_SEARCH.md` for architecture details
4. Read `SYSTEM_PROMPTS.md` to understand AI constraints

### For Frontend
1. Update Flutter app to call `/agent-ia/search` instead of `/agent-ia/chat`
2. Display ranked results with score badges
3. Show explanations under each result
4. Add "Find better ones" refinement button

### For Improvement
- [ ] Add A/B testing for prompts
- [ ] Implement search analytics
- [ ] Track user satisfaction with results
- [ ] Fine-tune scoring weights based on feedback
- [ ] Add user preference learning
- [ ] Implement caching for popular searches

---

## Troubleshooting

### Q: Tests fail with "ANTHROPIC_API_KEY not defined"
**A:** Add `ANTHROPIC_API_KEY=sk-ant-...` to `.env`

### Q: Search returns 0 results
**A:** Check if database has matching logements:
```bash
# Query database directly
curl http://localhost:1337/api/logements?filters[price][$lte]=300
```

### Q: Explanations are generic
**A:** Check Claude API key is working, ensure sufficient context in prompts

### Q: Scoring seems off
**A:** Verify scoring weights in `scoring-engine.js`:
- Budget: 30%
- Distance: 20%
- Preferences: 40%
- Reviews: 10%

---

## Documentation

Complete guides available:

- **`INTELLIGENT_SEARCH.md`** - Full architecture, code examples, flow diagrams
- **`SYSTEM_PROMPTS.md`** - How to write robust prompts, constraints, examples
- **`backend/README.md`** - API endpoints and configuration

---

## Status

✅ **PRODUCTION READY**

- All 4 services created and integrated
- 2 new endpoints fully functional
- Database-first security model implemented
- Test script validates all scenarios
- Complete documentation provided
- AI constraints properly enforced

**Ship it!** 🚀

---

Created: April 2026 | System: SmartStay Agent IA | Version: 1.0
