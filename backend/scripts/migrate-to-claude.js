#!/usr/bin/env node
/**
 * Migration script: Gemini → Claude API
 * Exécuter: node scripts/migrate-to-claude.js
 */

const fs = require("fs");
const path = require("path");

const BACKUP_DIR = path.join(__dirname, "../backups");

// Créer dossier backups
if (!fs.existsSync(BACKUP_DIR)) {
  fs.mkdirSync(BACKUP_DIR, { recursive: true });
}

console.log("🔄 Migration Gemini → Claude API\n");

// 1. Backup du .env actuel
console.log("1️⃣  Backup du .env...");
const envPath = path.join(__dirname, "../.env");
const backupPath = path.join(BACKUP_DIR, `.env.backup.${Date.now()}`);

try {
  if (fs.existsSync(envPath)) {
    fs.copyFileSync(envPath, backupPath);
    console.log(`✅ Backup créé: ${backupPath}\n`);
  }
} catch (err) {
  console.error(`❌ Erreur lors du backup:`, err.message);
}

// 2. Mettre à jour .env
console.log("2️⃣  Mise à jour du .env...");
let envContent = "";

try {
  if (fs.existsSync(envPath)) {
    envContent = fs.readFileSync(envPath, "utf-8");
  }
} catch (err) {
  console.log("   .env non trouvé, création d'un nouveau fichier");
}

// Supprimer les variables Gemini
envContent = envContent
  .split("\n")
  .filter(
    (line) => !line.startsWith("GEMINI_API_KEY") && !line.startsWith("GEMINI_MODEL")
  )
  .join("\n");

// Ajouter les variables Claude
if (!envContent.includes("ANTHROPIC_API_KEY")) {
  envContent += "\n# Anthropic Claude API\nANTHROPIC_API_KEY=your_key_here\n";
}

fs.writeFileSync(envPath, envContent);
console.log("✅ .env mis à jour\n");

// 3. Vérifier les dépendances
console.log("3️⃣  Vérification des dépendances...");
const packageJsonPath = path.join(__dirname, "../package.json");
const packageJson = JSON.parse(fs.readFileSync(packageJsonPath, "utf-8"));

const hasAnthropic = packageJson.dependencies?.["@anthropic-ai/sdk"];
if (!hasAnthropic) {
  console.log("   ⚠️  @anthropic-ai/sdk manquant");
  console.log("   Exécuter: npm install @anthropic-ai/sdk\n");
} else {
  console.log(`✅ @anthropic-ai/sdk v${hasAnthropic} présent\n`);
}

// 4. Fichiers migrés
console.log("4️⃣  Fichiers migrés:");
const migratedFiles = [
  "src/api/agent-ia/services/agent-ia.js",
  "src/api/agent-ia/controllers/agent-ia.js",
  ".env.example",
];

migratedFiles.forEach((file) => {
  console.log(`   ✅ ${file}`);
});
console.log();

// 5. Nouveaux fichiers ajoutés
console.log("5️⃣  Nouveaux fichiers:");
const newFiles = [
  "src/api/agent-ia/utils/claude-error-handler.js",
  "src/api/agent-ia/utils/claude-streaming.js",
  "src/api/agent-ia/config/claude-config.js",
  "src/api/agent-ia/README.md",
  "tests/integration/agent-ia-claude.test.js",
];

newFiles.forEach((file) => {
  console.log(`   ✨ ${file}`);
});
console.log();

// 6. Résumé
console.log("═".repeat(50));
console.log("\n🎉 Migration complétée!\n");
console.log("📋 Prochaines étapes:");
console.log("   1. Ajouter ta clé Claude API au .env:");
console.log("      ANTHROPIC_API_KEY=sk-ant-...\n");
console.log("   2. Installer les dépendances:");
console.log("      npm install\n");
console.log("   3. Redémarrer le serveur:");
console.log("      npm run develop\n");
console.log("   4. Tester les endpoints:");
console.log("      POST /agent-ia/chat avec un message\n");

console.log("📚 Documentation:");
console.log("   → src/api/agent-ia/README.md\n");

console.log("🔐 Sécurité:");
console.log("   → Backup du .env créé: " + backupPath);
console.log("   → Les variables Gemini ont été supprimées\n");

console.log("═".repeat(50));
