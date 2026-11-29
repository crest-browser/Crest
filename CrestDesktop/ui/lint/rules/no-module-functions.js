/**
 * @param {string} filename
 * @returns {boolean}
 */
function isExemptFile(filename) {
    const normalized = filename.replaceAll("\\", "/");
    return (
        normalized === "app/src/main.ts" || normalized.endsWith("/app/src/main.ts") || normalized.endsWith(".svelte")
    );
}

/**
 * @param {any} expression
 * @returns {any}
 */
function unwrapTypeExpressions(expression) {
    let current = expression;
    while (
        current &&
        (current.type === "TSAsExpression" ||
            current.type === "TSSatisfiesExpression" ||
            current.type === "TSTypeAssertion" ||
            current.type === "TSNonNullExpression")
    ) {
        current = current.expression;
    }
    return current;
}

/**
 * @param {any} expression
 * @returns {boolean}
 */
function isFunctionInitializer(expression) {
    const unwrapped = unwrapTypeExpressions(expression);
    return (
        unwrapped !== null &&
        unwrapped !== undefined &&
        (unwrapped.type === "ArrowFunctionExpression" || unwrapped.type === "FunctionExpression")
    );
}

/** @type {import("eslint").Rule.RuleModule} */
export default {
    meta: {
        type: "problem",
        docs: {
            description: "Disallow module-scope functions and mutable module-scope state in TypeScript files.",
        },
        schema: [],
        messages: {
            noModuleFunction:
                "Move module-level functions onto a class. Behavior belongs on an object, not a standalone function.",
            noModuleMutableState: "Do not keep mutable state at module scope ({{kind}}); move state onto a class.",
        },
    },
    create(context) {
        if (isExemptFile(context.filename)) {
            return {};
        }

        return {
            Program(node) {
                for (const statement of node.body) {
                    if (statement.type === "FunctionDeclaration") {
                        context.report({ node: statement, messageId: "noModuleFunction" });
                        continue;
                    }

                    if (statement.type === "ExportDefaultDeclaration") {
                        const declaration = statement.declaration;
                        if (declaration.type === "FunctionDeclaration" || isFunctionInitializer(declaration)) {
                            context.report({ node: statement, messageId: "noModuleFunction" });
                        }
                        continue;
                    }

                    const target =
                        statement.type === "ExportNamedDeclaration" && statement.declaration
                            ? statement.declaration
                            : statement;

                    if (target.type === "FunctionDeclaration") {
                        context.report({ node: statement, messageId: "noModuleFunction" });
                        continue;
                    }

                    if (target.type === "VariableDeclaration") {
                        if (target.kind === "let" || target.kind === "var") {
                            context.report({
                                node: target,
                                messageId: "noModuleMutableState",
                                data: { kind: target.kind },
                            });
                        }
                        for (const declarator of target.declarations) {
                            if (declarator.init && isFunctionInitializer(declarator.init)) {
                                context.report({ node: declarator, messageId: "noModuleFunction" });
                            }
                        }
                    }
                }
            },
        };
    },
};
