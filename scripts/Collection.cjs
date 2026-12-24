// --list sırasında tarayıcı başlatmadan her proje ve testin kimliğini döndür.
const { relative, sep } = require("node:path");

module.exports = class Collection {
  onBegin(config, suite) {
    const rows = suite.allTests().map((test) => ({
      file: relative(config.rootDir, test.location.file).split(sep).join("/"),
      id: test.id,
      project: test.parent.project()?.name ?? "",
      skipped: test.expectedStatus === "skipped",
    }));
    process.stdout.write(JSON.stringify(rows) + "\n");
  }

  onError(error) {
    process.stderr.write((error.message ?? "Test toplanamadı.") + "\n");
  }
};
