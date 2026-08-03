import { useState } from "react";
import { httpsCallable } from "firebase/functions";
import { functions } from "../firebase";

export type ReportType = "monthly" | "player" | "financial" | "bet" | "turf_expense";

export interface ReportRequest {
  type: ReportType;
  from: string; // ISO date
  to: string; // ISO date
  playerId?: string;
}

/** Thin wrapper over the `generateReport` callable (see
 * firebase/functions/src/callable/generateReport.ts) — that function
 * assembles the raw rows; this app renders them to PDF/Excel. */
export function useGenerateReport() {
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const generate = async (
    request: ReportRequest,
  ): Promise<Record<string, unknown> | null> => {
    setLoading(true);
    setError(null);
    try {
      const callable = httpsCallable(functions, "generateReport");
      const result = await callable(request);
      return result.data as Record<string, unknown>;
    } catch (err) {
      setError(err instanceof Error ? err.message : "Failed to generate report.");
      return null;
    } finally {
      setLoading(false);
    }
  };

  return { generate, loading, error, clearError: () => setError(null) };
}
