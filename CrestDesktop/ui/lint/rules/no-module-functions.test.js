import { describe, it } from "node:test";
import { RuleTester } from "eslint";
import tseslint from "typescript-eslint";

import rule from "./no-module-functions.js";

RuleTester.describe = describe;
RuleTester.it = it;
RuleTester.itOnly = it.only;

const tester = new RuleTester({
    languageOptions: {
        parser: tseslint.parser,
    },
});

tester.run("crest/no-module-functions", rule, {
    valid: [
        {
            filename: "app/src/SidebarResize.ts",
            code: `export class SidebarResize {
    public run(): void {
        let count = 0;
        const step = () => count + 1;
        function inner(): number {
            return step();
        }
        count = inner();
    }
}`,
        },
        {
            filename: "app/src/constants.ts",
            code: `export const LIMIT = 42;
const LABEL = "crest";
export type Width = number;`,
        },
        {
            filename: "app/src/main.ts",
            code: `let started = false;
function boot(): void {
    started = true;
}
const finish = () => started;
boot();
finish();`,
        },
        {
            filename: "/workspace/CrestDesktop/ui/app/src/main.ts",
            code: `var flag = 1;
export const run = () => flag;`,
        },
    ],
    invalid: [
        {
            filename: "app/src/actions.ts",
            code: `export function doWork(): void {}`,
            errors: [{ messageId: "noModuleFunction" }],
        },
        {
            filename: "app/src/actions.ts",
            code: `const compute = (x: number) => x + 1;`,
            errors: [{ messageId: "noModuleFunction" }],
        },
        {
            filename: "app/src/actions.ts",
            code: `export const compute = (function (x: number) { return x; }) as (x: number) => number;`,
            errors: [{ messageId: "noModuleFunction" }],
        },
        {
            filename: "app/src/state.ts",
            code: `let currentId: string | null = null;`,
            errors: [{ messageId: "noModuleMutableState" }],
        },
        {
            filename: "app/src/state.ts",
            code: `export var legacy = 0;`,
            errors: [{ messageId: "noModuleMutableState" }],
        },
        {
            filename: "app/src/other/main.ts",
            code: `function notExempt(): void {}`,
            errors: [{ messageId: "noModuleFunction" }],
        },
    ],
});
