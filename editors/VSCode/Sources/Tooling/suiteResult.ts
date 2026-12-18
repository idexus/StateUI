// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import { SuiteResult } from "./protocol";

/** The phases to report as failures, including a failed process or an incomplete selection. */
export function failedPhases(result: SuiteResult): string[] {
    return result.phases.filter(phase => phase.status === "failed").map(phase => phase.name);
}

/** A single skipped test or a selection containing only skips has no passing test. */
export function allSkipped(result: SuiteResult): boolean {
    return result.phases.length > 0 && result.phases.every(phase => phase.status === "skipped");
}
