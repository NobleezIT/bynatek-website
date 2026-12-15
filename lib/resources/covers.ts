import excelPythonCover from "./excel-python-cover.jpg";

export function getResourceCover(slug: string) {
  if (slug === "what-can-you-do-with-excel-and-python") {
    return {
      image: excelPythonCover,
      alt: "A business owner at a laptop displaying a spreadsheet and a sales bar chart.",
    };
  }
}
