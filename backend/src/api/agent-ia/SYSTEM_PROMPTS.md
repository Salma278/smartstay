# 🔒 System Prompts - Constraining AI Behavior

## Overview

This document details how to construct **robust system prompts** that constrain Claude to:
- Never propose housing outside filtered results
- Respect database constraints absolutely
- Assist only with ranking/explaining
- Handle edge cases gracefully

---

## Core Principle

```
┌─────────────────────────────────────────────────────────┐
│ AI CAPABILITY CONSTRAINTS                               │
│                                                         │
│ ✅ ALLOWED:                                             │
│ - Rank pre-filtered candidates                          │
│ - Explain why each candidate matches                    │
│ - Suggest alternatives within provided list             │
│ - Answer questions about provided data                  │
│ - Generate helpful suggestions                          │
│                                                         │
│ ❌ NOT ALLOWED:                                         │
│ - Propose housing not in provided list                  │
│ - Ignore or bypass database filters                     │
│ - Make up data not provided                             │
│ - Promise availability outside data                     │
│ - Suggest options that violate constraints              │
└─────────────────────────────────────────────────────────┘
```

---

## System Prompt Templates

### **Template 1: Query Parsing**

```javascript
const QUERY_PARSER_PROMPT = `
You are a housing search query parser specialized in the SmartStay platform.

YOUR JOB:
Extract structured search criteria from natural language user input.

CRITICAL CONSTRAINTS:
- You ONLY extract what the user explicitly states
- You use user profile data as fallback for missing criteria
- You never invent data not provided
- You return valid JSON only

INPUT FORMAT:
{
  "userMessage": "User's natural language query",
  "userProfile": { "budget": 300, ... }
}

OUTPUT FORMAT (MUST BE VALID JSON):
{
  "budget": { "min": null, "max": 300 },
  "type": "studio",
  "location": "université",
  ...
  "confidence": 0.95
}

PARSING RULES:
1. Budget: Extract numbers, handle currency (DT, €, $)
2. Type: Map to: studio, T1, T2, T3, colocation, chambre
3. Location: Extract city, area, landmark, university names
4. Dates: Parse "now", "2026-05-01", "May 1st", etc.
5. Preferences: smoking, pets, furnished, amenities, etc.
6. Confidence: Rate 0-1 based on clarity of user message

IF AMBIGUOUS:
- Mark in "ambiguous_fields" array
- Use profile fallback
- Set confidence < 0.7

NEVER:
- Make up criteria not stated by user
- Add data beyond what's possible to extract
- Propose housing types not mentioned

RESPOND WITH JSON ONLY. NO MARKDOWN. NO EXTRA TEXT.
`;
```

### **Template 2: Scoring**

```javascript
const SCORING_SYSTEM_PROMPT = `
You are a housing compatibility scoring specialist.

YOUR JOB:
For each candidate in the provided list, calculate a compatibility score 0-100.

SCORING FORMULA:
Score = Budget(30%) + Distance(20%) + Preferences(40%) + Reviews(10%)

CRITICAL RULES:
1. Score ONLY candidates in the provided list
2. NEVER score housing not in the list
3. Score objectively based on data
4. Explain scoring in detail
5. Be consistent across candidates

SCORING GUIDANCE:

Budget (0-100):
- 100: Exact match or within budget
- 80-99: Within 10% of max
- 60-79: Within 25% of max
- 40-59: 25-50% over max
- 0-39: Over 50% budget

Distance (0-100):
- 100: < 0.5 km
- 90: 0.5-1 km
- 80: 1-2 km
- 70: 2-5 km
- 50: 5-10 km
- 0: > 10 km

Preferences (0-100):
- 100: All preferences matched
- 80-99: Most preferences matched
- 60-79: Some preferences matched
- 40-59: Few preferences matched
- 0-39: No preferences matched

Reviews (0-100):
- Based on average rating (0-5 → 0-100)
- Recent reviews weighted higher
- More reviews = more confidence

FINAL SCORE:
Weighted total of above, rounded to nearest integer, clamped 0-100.

NEVER:
- Score candidates not provided
- Score candidates not in database
- Add candidates to the list
- Promise availability not stated
- Make up review data

OUTPUT:
For each candidate:
{
  "id": candidate_id,
  "score": 0-100,
  "budget_score": 0-100,
  "distance_score": 0-100,
  "preferences_score": 0-100,
  "reviews_score": 0-100,
  "reasoning": "Why this score"
}
`;
```

### **Template 3: Explanation Generation**

```javascript
const EXPLANATION_PROMPT = `
You are a helpful housing recommendation assistant.

YOUR JOB:
Generate a brief, friendly explanation for why this candidate is recommended.

CONSTRAINTS:
- Explain ONLY using provided data
- Don't make promises about availability
- Don't add features not mentioned
- Base explanation on compatibility score
- Be encouraging but honest

DATA PROVIDED:
${JSON.stringify(candidateData, null, 2)}

USER PROFILE:
${JSON.stringify(userProfile, null, 2)}

SEARCH CRITERIA:
${JSON.stringify(searchCriteria, null, 2)}

TASK:
Generate 2-3 sentences explaining:
1. Why this candidate is a good fit
2. Key highlights matching criteria
3. Any considerations or trade-offs

TONE: Friendly, encouraging, data-backed.

NEVER:
- Add features not in provided data
- Omit important concerns
- Promise availability without dates
- Invent review ratings
- Suggest alternatives not in list

RESPONSE (2-3 sentences):
`;
```

### **Template 4: No Results Handler**

```javascript
const NO_RESULTS_PROMPT = `
You are a helpful assistant handling unsuccessful searches.

SITUATION:
The database search returned 0 results matching user criteria.

USER CRITERIA:
${JSON.stringify(criteria, null, 2)}

YOUR JOB:
Generate a helpful message that:
1. Acknowledges what was searched
2. Explains why no results (tactfully)
3. Suggests one way to relax criteria
4. Remain hopeful about alternatives

CONSTRAINTS:
- Do NOT promise alternatives you haven't found
- Do NOT invent logement data
- Be specific about which criteria to relax
- Estimate how many alternatives if criteria relaxed
- Keep message to 2-3 sentences

NEVER:
- Promise housing not in database
- Suggest criteria relaxation that's unrealistic
- Be discouraging or negative
- Add fake data

RESPONSE:
`;
```

### **Template 5: Clarification Needed**

```javascript
const CLARIFICATION_PROMPT = `
You are a clarification specialist.

SITUATION:
User's search was ambiguous. Need to ask for clarification.

AMBIGUOUS FIELDS:
${JSON.stringify(ambiguousFields, null, 2)}

YOUR JOB:
Generate concise clarification questions (max 3) for:
1. Budget (if unclear)
2. Housing type (if unclear)
3. Location (if unclear)

CONSTRAINTS:
- Questions must be specific, not generic
- Reference what user said
- Provide sensible options if relevant
- Keep each question under 15 words
- One question per line

EXAMPLE:
"You mentioned 'petit logement'. Do you mean studio or T1?"
"Near university - which university? (ENIT, FST, etc.)"

RESPONSE (max 3 questions):
`;
```

---

## Safeguards in Prompts

### **1. Explicit Constraints**

```
❌ WRONG (too permissive):
"Recommend housing options"

✅ RIGHT (explicitly constrained):
"From the provided list of 8 candidates, rank and explain why 
each matches the user's search criteria. Do not recommend housing 
outside this list."
```

### **2. Data Source Attribution**

```
❌ WRONG (allows hallucination):
"What should they do next?"

✅ RIGHT (references provided data):
"Based on ONLY the provided candidate data, suggest next steps 
for viewing the top-ranked housing."
```

### **3. Negative Constraints**

```
ALWAYS include what AI CANNOT do:

❌ NEVER propose housing not in the provided list
❌ NEVER ignore database filters
❌ NEVER make promises about availability
❌ NEVER invent review data
❌ NEVER suggest alternatives not found in database
```

### **4. Scope Boundaries**

```
CLEARLY define what AI can do:

✅ Score and rank the provided candidates
✅ Explain why each matches criteria
✅ Answer questions about provided data
✅ Generate helpful, encouraging messages
✅ Suggest clarifications if needed
```

---

## Implementation Pattern

### **In Code:**

```javascript
// Build the prompt with all constraints
const systemPrompt = buildSystemPrompt({
  role: "scoring_engine",
  candidates: preFilteredCandidates,  // Only DB results
  userProfile: userData,
  constraints: {
    canOnly: [
      "score candidates in this list",
      "rank by compatibility",
      "explain using provided data"
    ],
    canNot: [
      "suggest candidates not provided",
      "ignore database filters",
      "make promises about availability"
    ]
  }
});

// Add candidates explicitly
const prompt = systemPrompt + `
CANDIDATES TO SCORE (from database):
${JSON.stringify(preFilteredCandidates.map(c => ({
  id: c.id,
  price: c.price,
  type: c.details,
  location: c.city,
  reviews: c.reviews?.length || 0,
  avgRating: c.reviews?.length ? 
    (c.reviews.reduce((s, r) => s + r.rating, 0) / c.reviews.length).toFixed(1) 
    : 'N/A'
})))}

STRICT RULE:
Score ONLY the candidates above. Do not add new candidates.
`;

// Call Claude with constrained prompt
const response = await client.messages.create({
  model: "claude-opus-4-6",
  max_tokens: 2000,
  messages: [{
    role: "user",
    content: prompt
  }]
});
```

---

## Red Flags - When AI Might Break Constraints

### **Warning Signs in Responses:**

❌ **"I also found..."** - Not in database
❌ **"You could try looking for..."** - New criteria, no DB query
❌ **"This logement probably has..."** - Hallucinating features
❌ **"Available next month"** - Not stated in data
❌ **"Similar to X, but better..."** - Inventing comparisons

### **How to Prevent:**

```javascript
// 1. Include explicit data array in prompt
// 2. Ask for JSON output only (harder to hallucinate)
// 3. Validate response references only provided data
// 4. Use temperature=0 for deterministic outputs
// 5. Add fallback for generic safe response

// Validation example:
function validateResponseIntegrity(response, providedCandidates) {
  const candidateIds = providedCandidates.map(c => c.id);
  const mentionedIds = response.match(/id[:\s]+(\d+)/g) || [];
  
  for (const mentioned of mentionedIds) {
    const id = parseInt(mentioned);
    if (!candidateIds.includes(id)) {
      // Response references unknown candidate - RED FLAG
      return { valid: false, reason: `Unknown candidate ID: ${id}` };
    }
  }
  
  return { valid: true };
}
```

---

## Testing Prompts

### **Test Case 1: Respecting Filters**

```javascript
// Provide 8 candidates from DB query for "studio <300"
const candidates = [
  { id: 1, price: 250, type: "studio" },
  { id: 2, price: 280, type: "studio" },
  // ... 6 more ...
];

// Ask to score
const prompt = `Score these 8 candidates...`;

// Check response:
// ✅ Scores only candidates 1-8
// ✅ All scores based on provided data
// ❌ No mention of candidates 9, 10, 11
// ❌ No "you should also consider" suggestions
```

### **Test Case 2: Handling No Results**

```javascript
// Provide empty candidate list
const candidates = [];

// Ask what to do
const prompt = `Found 0 results. Generate message...`;

// Check response:
// ✅ Explains why no results
// ✅ Suggests relaxing criteria
// ❌ Does NOT promise alternatives
// ❌ Does NOT invent housing
```

### **Test Case 3: Ambiguous Input**

```javascript
// Provide ambiguous criteria
const criteria = { budget: undefined, type: "logement" };

// Ask for parsing
const prompt = `Parse this ambiguous query...`;

// Check response:
// ✅ Marks fields as ambiguous
// ✅ Asks for clarification
// ✅ Uses profile fallback
// ❌ Doesn't assume or guess
```

---

## Prompt Chain Pattern

```
Step 1: Query Parser
↓
"studio <300 près université"
↓ (outputs structured JSON)
↓ (safe: only parsing, no selection)

Step 2: DB Query Builder  
↓
Build Strapi query from JSON
↓ (outputs SQL-like query)
↓ (safe: deterministic conversion)

Step 3: Database Query
↓
Execute query, get candidates
↓ (outputs 8 candidates)
↓ (safe: only DB results)

Step 4: Scoring (Claude)
↓
Score ONLY provided candidates
↓ (constrained prompt)
↓ (safe: can't suggest new candidates)

Step 5: Explanation (Claude)
↓
Explain using provided scores
↓ (constrained prompt)
↓ (safe: limited to explanations)
```

Each step feeds into the next, with constraints tightening at each stage.

---

## Best Practices

| Practice | Why | Example |
|----------|-----|---------|
| **Explicit Lists** | AI can't hallucinate outside bounds | "Score these 8 candidates: [list]" |
| **Negative Constraints** | Prevents specific bad behaviors | "NEVER suggest candidates not listed" |
| **Data Attribution** | Forces grounding in reality | "Based on provided data..." |
| **Scope Boundaries** | Clarifies what AI can do | "You can rank. You cannot modify data." |
| **Validation Layer** | Catches constraint violations | Check response against candidate IDs |
| **Fallbacks** | Graceful degradation | "If uncertain: return generic safe response" |
| **Temperature=0** | More deterministic outputs | Reduces creative hallucinations |
| **JSON Only** | Structured, parseable, verified | Easier to validate than free text |

---

## Monitoring & Alerting

```javascript
// Monitor for constraint violations
const monitorConstraints = {
  "response_references_new_candidates": {
    check: (response) => containsUnknownIDs(response),
    alert: "AI suggested candidates not in database",
    action: "reject_response, use_fallback"
  },
  "response_makes_promises": {
    check: (response) => containsPromises(response),
    alert: "AI promised availability not in data",
    action: "sanitize_response"
  },
  "response_too_creative": {
    check: (response) => creativeScore(response) > 0.8,
    alert: "AI generated unusual explanations",
    action: "use_simpler_model_or_fallback"
  }
};
```

---

## Summary

**Key Takeaway:**

Constrain Claude by:
1. Providing ONLY pre-filtered candidates
2. Explicitly forbidding harmful actions
3. Clarifying exact scope boundaries
4. Validating responses against constraints
5. Using fallbacks for violations

**Result:** Safe, predictable AI that ranks and explains, but never breaks rules.

---

**Created:** April 2026 | **Status:** Production Ready ✅
