# Build the public report using an existing XeLaTeX installation.
# Run with Rscript scripts/build_report.R, including from another directory.

find_project_root <- function() {
  command <- commandArgs(trailingOnly = FALSE)
  file_arg <- grep("^--file=", command, value = TRUE)
  script_paths <- if (length(file_arg)) {
    gsub("~+~", " ", sub("^--file=", "", file_arg), fixed = TRUE)
  } else character()
  for (frame in sys.frames()) {
    if (!is.null(frame$ofile)) script_paths <- c(script_paths, frame$ofile)
  }
  script_paths <- script_paths[file.exists(script_paths)]
  candidates <- unique(c(dirname(normalizePath(script_paths, mustWork = TRUE)), getwd()))
  for (candidate in candidates) {
    repeat {
      if (file.exists(file.path(candidate, "main.tex")) &&
          file.exists(file.path(candidate, "00_RUN_REPORT.R"))) {
        return(candidate)
      }
      parent <- dirname(candidate)
      if (identical(parent, candidate)) break
      candidate <- parent
    }
  }
  stop("Cannot find the project root containing main.tex and 00_RUN_REPORT.R. ",
       "Run this script from the project or pass its full path to Rscript.", call. = FALSE)
}

build_report <- function() {
  project_root <- find_project_root()
  xelatex <- unname(Sys.which("xelatex"))
  if (!nzchar(xelatex)) {
    stop("XeLaTeX was not found on PATH. Install a TeX distribution with XeLaTeX ",
         "and make its executable available on PATH, then run this script again. ",
         "This script does not install software or fonts.", call. = FALSE)
  }

  previous_directory <- setwd(project_root)
  on.exit(setwd(previous_directory), add = TRUE)
  build_directory <- tempfile("sake-report-build-", tmpdir = tempdir())
  if (!dir.create(build_directory)) {
    stop("Could not create a temporary directory for the LaTeX build.", call. = FALSE)
  }
  output_name <- "Sakenowa_Regional_Dryness"
  arguments <- c("-interaction=nonstopmode", "-halt-on-error", "-file-line-error",
                 paste0("-jobname=", output_name),
                 paste0("-output-directory=", shQuote(build_directory)), "main.tex")
  for (pass in seq_len(2L)) {
    console_log <- file.path(build_directory, paste0("xelatex-pass-", pass, ".txt"))
    status <- system2(xelatex, arguments, stdout = console_log, stderr = console_log)
    if (status != 0L) {
      details <- if (file.exists(console_log)) {
        paste(tail(readLines(console_log, warn = FALSE), 40L), collapse = "\n")
      } else "No compiler output was recorded."
      stop("XeLaTeX failed on pass ", pass, " (exit status ", status, ").\n",
           details, call. = FALSE)
    }
  }

  built_pdf <- file.path(build_directory, paste0(output_name, ".pdf"))
  destination <- file.path(project_root, paste0(output_name, ".pdf"))
  if (!file.exists(built_pdf) || !file.copy(built_pdf, destination, overwrite = TRUE)) {
    stop("The compiled PDF could not be copied to the project root.", call. = FALSE)
  }
  message("Report built: ", destination)
  message("Intermediate files were written to the R temporary directory.")
  invisible(destination)
}

build_report()
