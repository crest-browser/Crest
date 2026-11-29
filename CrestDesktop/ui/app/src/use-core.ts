import { CoreVersions } from "./core/CoreVersions";

/**
 * The read model's version, which follows every batch the core publishes
 * (`CoreVersions.coreVersion`): an expression that reads the read model reads
 * this first, as
 * `$derived.by(() => (useCoreVersion(session), session.core.state.pages.get(id)))`.
 */
export const useCoreVersion = CoreVersions.coreVersion;

/** The read model, followed as `useCoreVersion` follows it (`CoreVersions.coreState`). */
export const coreState = CoreVersions.coreState;

/** The development engine's frames' version, followed as `useCoreVersion` follows the core's. */
export const useEngineVersion = CoreVersions.engineVersion;
