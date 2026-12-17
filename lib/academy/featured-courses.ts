import { preIntakeCourses } from "./pre-intake";

export const featuredAcademyCourses = [
  {
    title: preIntakeCourses["computer-essentials"].title,
    applicationSlug: "computer-essentials",
    duration: "8 weeks",
    description: "Build confidence using a computer and learn practical skills for work, school and everyday tasks.",
    audience: "Beginners who want hands-on practice with computers, Microsoft Office and Google Workspace.",
    outcomes: [
      "Organise files and folders and manage everyday computer tasks.",
      "Create and format documents in Microsoft Word and Google Docs.",
      "Build simple spreadsheets in Microsoft Excel and Google Sheets.",
      "Create presentations and share files using Microsoft Office and Google Workspace.",
    ],
    fees: [
      { format: "In-person group", amount: "₦40,000" },
      { format: "In-person one-to-one", amount: "₦60,000" },
    ],
  },
  {
    title: preIntakeCourses["data-analysis-excel-power-bi-sql"].title,
    applicationSlug: "data-analysis-excel-power-bi-sql",
    duration: "12 weeks",
    description: "Turn raw data into meaningful insights using Excel, Power BI and SQL.",
    audience: "Beginners, students, business owners and working professionals interested in data analysis, business intelligence and reporting.",
    outcomes: [
      "Clean, organise and summarise data using Excel formulas, pivot tables and charts.",
      "Retrieve, filter, aggregate and combine data using SQL queries.",
      "Import and transform data in Power Query and build interactive Power BI dashboards.",
      "Use basic data modelling and DAX measures to calculate and present business metrics.",
      "Complete a practical analysis project using Excel, Power BI and SQL.",
    ],
    fees: [
      { format: "In-person group", amount: "₦50,000" },
      { format: "Online group", amount: "₦30,000" },
      { format: "In-person one-to-one", amount: "₦120,000" },
    ],
  },
  {
    title: preIntakeCourses["data-analysis-excel-python"].title,
    applicationSlug: "data-analysis-excel-python",
    duration: "10 weeks",
    description: "Learn to turn raw data into clear reports using Excel and Python.",
    audience: "Beginners, students and working professionals who want to analyse and present data with Excel and Python.",
    outcomes: [
      "Clean and organise data, including missing values, duplicates and inconsistent entries.",
      "Use Excel formulas, pivot tables and charts to answer questions about a dataset.",
      "Use Python and pandas to summarise data and produce visualisations.",
      "Explain your findings in a short report that someone else can act on.",
    ],
    fees: [
      { format: "In-person group", amount: "₦45,000" },
      { format: "Online group", amount: "₦30,000" },
      { format: "In-person one-to-one", amount: "₦120,000" },
    ],
  },
  {
    title: preIntakeCourses["data-science-python"].title,
    applicationSlug: "data-science-python",
    duration: "12 weeks",
    description: "Work through a data science project in Python, from preparing a dataset to evaluating and explaining a model.",
    audience: "Learners who are comfortable with basic Python and want to progress into data science.",
    outcomes: [
      "Prepare and explore datasets using Python and pandas.",
      "Use charts and summary statistics to identify patterns and ask better questions.",
      "Build and evaluate introductory regression and classification models.",
      "Explain your results, including where a model is useful and where it falls short.",
    ],
    fees: [
      { format: "In-person group", amount: "₦60,000" },
      { format: "Online group", amount: "₦35,000" },
      { format: "In-person one-to-one", amount: "₦150,000" },
    ],
  },
  {
    title: preIntakeCourses["programming-fundamentals-python"].title,
    applicationSlug: "programming-fundamentals-python",
    duration: "8 weeks",
    description: "Start writing Python programs and build confidence solving everyday problems with code.",
    audience: "First-time programmers and anyone who wants a foundation before moving into data analysis, automation or more advanced Python.",
    outcomes: [
      "Write programs using variables, conditions, loops and functions.",
      "Store and process information with lists and dictionaries.",
      "Read simple files and troubleshoot common programming errors.",
      "Build small programs that combine these skills to solve practical problems.",
    ],
    fees: [
      { format: "In-person", amount: "₦40,000" },
      { format: "Online", amount: "₦20,000" },
    ],
  },
] as const;
