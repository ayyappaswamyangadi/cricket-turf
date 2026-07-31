import { pdf } from "@react-pdf/renderer";
import { ReportDocument, type ReportDocumentProps } from "./ReportDocument";

export async function downloadPdfReport(
  props: ReportDocumentProps,
  filename: string,
): Promise<void> {
  const blob = await pdf(<ReportDocument {...props} />).toBlob();
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename.endsWith(".pdf") ? filename : `${filename}.pdf`;
  link.click();
  URL.revokeObjectURL(url);
}
