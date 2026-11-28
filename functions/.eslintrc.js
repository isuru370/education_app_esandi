module.exports = {
  root: true,
  env: {
    es6: true,
    node: true,
  },
  extends: [
    "eslint:recommended",
    "plugin:import/errors",
    "plugin:import/warnings",
    "plugin:import/typescript",
    "google",
    "plugin:@typescript-eslint/recommended",
  ],
  parser: "@typescript-eslint/parser",
  parserOptions: {
    project: ["tsconfig.json", "tsconfig.dev.json"],
    sourceType: "module",
  },
  ignorePatterns: ["/lib/**/*", "/generated/**/*"],
  plugins: ["@typescript-eslint", "import"],
  rules: {
    quotes: ["error", "double"],
    indent: ["error", 2],

    "import/no-unresolved": "off",
    "require-jsdoc": "off",
    "@typescript-eslint/no-explicit-any": "off",

    // Disable formatting rules
    "object-curly-spacing": "off",
    "quote-props": "off",
    "eol-last": "off",
    "@typescript-eslint/no-unused-vars": "off",
    "max-len": "off",
  },
};
