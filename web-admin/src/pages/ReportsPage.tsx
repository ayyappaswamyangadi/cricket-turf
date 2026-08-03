import { useState } from "react";
import {
  Box,
  Button,
  MenuItem,
  Select,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  TextField,
  Typography,
  type SelectChangeEvent,
} from "@mui/material";
import PictureAsPdfIcon from "@mui/icons-material/PictureAsPdfOutlined";
import GridOnIcon from "@mui/icons-material/GridOnOutlined";
import { useGenerateReport, type ReportType } from "../hooks/useGenerateReport";
import { usePlayers } from "../hooks/usePlayers";
import { downloadPdfReport } from "../lib/pdf/downloadPdf";
import { downloadExcelReport } from "../lib/excel/downloadExcel";
import ErrorSnackbar from "../components/ErrorSnackbar";

const reportLabels: Record<ReportType, string> = {
  monthly: "Monthly report",
  player: "Player report",
  financial: "Financial report",
  bet: "Bet report",
  turf_expense: "Turf expense report",
};

/** Each report type's raw rows (from the `generateReport` callable) have
 * a different shape — this is the one place that knows how to flatten
 * each into the generic columns/rows table both exporters share. */
function shapeReport(type: ReportType, result: Record<string, unknown>): { columns: string[]; rows: (string | number)[][] } {
  const rows = (result.rows as Record<string, unknown>[]) ?? [];

  switch (type) {
    case "financial":
    case "turf_expense":
      return {
        columns: ["Player", "Match", "Amount", "Status"],
        rows: rows.map((r) => [
          String(r.playerId ?? ""),
          String(r.matchId ?? ""),
          Number(r.amount ?? 0),
          String(r.status ?? ""),
        ]),
      };
    case "bet":
      return {
        columns: ["Match", "Amount/player", "Status", "Winning team"],
        rows: rows.map((r) => [
          String(r.matchId ?? ""),
          Number(r.amountPerPlayer ?? 0),
          String(r.status ?? ""),
          String((r.settlement as Record<string, unknown> | undefined)?.winningTeamId ?? "—"),
        ]),
      };
    case "player":
      return {
        columns: ["Match", "Runs", "Balls", "Wickets", "Won"],
        rows: rows.map((r) => [
          String(r.matchId ?? ""),
          Number(r.runs ?? 0),
          Number(r.ballsFaced ?? 0),
          Number(r.wickets ?? 0),
          r.won ? "Yes" : "No",
        ]),
      };
    case "monthly":
    default:
      return {
        columns: ["Match", "Venue", "Date", "Status"],
        rows: rows.map((r) => [
          String(r.name ?? ""),
          String(r.venue ?? ""),
          String(r.date ?? ""),
          String(r.status ?? ""),
        ]),
      };
  }
}

export default function ReportsPage() {
  const { generate, loading, error, clearError } = useGenerateReport();
  const { data: players } = usePlayers();

  const [type, setType] = useState<ReportType>("financial");
  const today = new Date().toISOString().slice(0, 10);
  const [from, setFrom] = useState(`${today.slice(0, 4)}-01-01`);
  const [to, setTo] = useState(today);
  const [playerId, setPlayerId] = useState("");
  const [report, setReport] = useState<{ columns: string[]; rows: (string | number)[][] } | null>(null);

  const handleGenerate = async () => {
    const result = await generate({
      type,
      from: new Date(from).toISOString(),
      to: new Date(to).toISOString(),
      playerId: type === "player" ? playerId : undefined,
    });
    if (result) setReport(shapeReport(type, result));
  };

  const filenameBase = `${type}_${from}_${to}`;

  return (
    <Box>
      <Typography variant="h5" gutterBottom>
        Reports
      </Typography>

      <Box sx={{ display: "flex", gap: 2, flexWrap: "wrap", alignItems: "center", mb: 3 }}>
        <Select
          size="small"
          value={type}
          onChange={(e: SelectChangeEvent) => setType(e.target.value as ReportType)}
        >
          {Object.entries(reportLabels).map(([value, label]) => (
            <MenuItem key={value} value={value}>
              {label}
            </MenuItem>
          ))}
        </Select>
        <TextField
          size="small"
          type="date"
          label="From"
          value={from}
          onChange={(e) => setFrom(e.target.value)}
          slotProps={{ inputLabel: { shrink: true } }}
        />
        <TextField
          size="small"
          type="date"
          label="To"
          value={to}
          onChange={(e) => setTo(e.target.value)}
          slotProps={{ inputLabel: { shrink: true } }}
        />
        {type === "player" && (
          <Select
            size="small"
            value={playerId}
            displayEmpty
            onChange={(e) => setPlayerId(e.target.value)}
          >
            <MenuItem value="" disabled>
              Select player
            </MenuItem>
            {players.map((p) => (
              <MenuItem key={p.id} value={p.id}>
                {p.nickname || p.name}
              </MenuItem>
            ))}
          </Select>
        )}
        <Button
          variant="contained"
          onClick={handleGenerate}
          disabled={loading || (type === "player" && !playerId)}
        >
          {loading ? "Generating…" : "Generate"}
        </Button>
      </Box>

      <ErrorSnackbar message={error} onClose={clearError} />

      {report && (
        <>
          <Box sx={{ display: "flex", gap: 1, mb: 2 }}>
            <Button
              startIcon={<PictureAsPdfIcon />}
              onClick={() =>
                downloadPdfReport(
                  {
                    title: reportLabels[type],
                    subtitle: `${from} to ${to}`,
                    columns: report.columns,
                    rows: report.rows,
                  },
                  filenameBase,
                )
              }
            >
              Export PDF
            </Button>
            <Button
              startIcon={<GridOnIcon />}
              onClick={() => downloadExcelReport(reportLabels[type], report.columns, report.rows, filenameBase)}
            >
              Export Excel
            </Button>
          </Box>
          <TableContainer>
            <Table size="small">
              <TableHead>
                <TableRow>
                  {report.columns.map((c) => (
                    <TableCell key={c}>{c}</TableCell>
                  ))}
                </TableRow>
              </TableHead>
              <TableBody>
                {report.rows.map((row, i) => (
                  // eslint-disable-next-line react/no-array-index-key
                  <TableRow key={i}>
                    {row.map((cell, j) => (
                      // eslint-disable-next-line react/no-array-index-key
                      <TableCell key={j}>{cell}</TableCell>
                    ))}
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </>
      )}
    </Box>
  );
}
