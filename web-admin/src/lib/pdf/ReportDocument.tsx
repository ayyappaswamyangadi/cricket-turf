import { Document, Page, Text, View, StyleSheet } from "@react-pdf/renderer";

const styles = StyleSheet.create({
  page: { padding: 32, fontSize: 10, fontFamily: "Helvetica" },
  title: { fontSize: 16, marginBottom: 4, fontFamily: "Helvetica-Bold" },
  subtitle: { fontSize: 10, color: "#555", marginBottom: 16 },
  table: { display: "flex", width: "100%" },
  row: { flexDirection: "row", borderBottomWidth: 1, borderBottomColor: "#eee", paddingVertical: 4 },
  headerRow: { flexDirection: "row", borderBottomWidth: 2, borderBottomColor: "#333", paddingBottom: 4, fontFamily: "Helvetica-Bold" },
  cell: { flex: 1, paddingRight: 8 },
});

export interface ReportDocumentProps {
  title: string;
  subtitle: string;
  columns: string[];
  rows: (string | number)[][];
}

/** Generic tabular report renderer — every report type (financial,
 * turf-expense, player, bet, monthly) shapes its rows into this same
 * columns/rows form (see ReportsPage) rather than each having a bespoke
 * PDF layout, since they're all fundamentally "a table with a title". */
export function ReportDocument({ title, subtitle, columns, rows }: ReportDocumentProps) {
  return (
    <Document>
      <Page size="A4" style={styles.page}>
        <Text style={styles.title}>{title}</Text>
        <Text style={styles.subtitle}>{subtitle}</Text>
        <View style={styles.table}>
          <View style={styles.headerRow}>
            {columns.map((c) => (
              <Text key={c} style={styles.cell}>
                {c}
              </Text>
            ))}
          </View>
          {rows.map((row, i) => (
            // eslint-disable-next-line react/no-array-index-key
            <View style={styles.row} key={i}>
              {row.map((cell, j) => (
                // eslint-disable-next-line react/no-array-index-key
                <Text style={styles.cell} key={j}>
                  {String(cell)}
                </Text>
              ))}
            </View>
          ))}
        </View>
      </Page>
    </Document>
  );
}
