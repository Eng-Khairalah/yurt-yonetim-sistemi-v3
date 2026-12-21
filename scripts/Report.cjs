// Kurulumun kullandığı yerel Playwright ve Chrome ile çevrimdışı yazdır.
const path = require("node:path")
const { pathToFileURL } = require("node:url")
const { chromium } = require("../src/web/node_modules/playwright")

async function printReport() {
  const docs = path.resolve(__dirname, "../docs")
  const browser = await chromium.launch({ channel: "chrome", headless: true })
  try {
    const page = await browser.newPage()
    const failures = []
    page.on("requestfailed", r => failures.push(r.url()))
    await page.emulateMedia({ media: "print" })
    await page.goto(pathToFileURL(path.join(docs, "rapor.html")).href)
    const info = await page.evaluate(async () => {
      await document.fonts.ready
      await Promise.all([...document.images].map(img => img.decode()))
      const pages = [...document.querySelectorAll(".page")]
      return {
        pages: pages.length,
        images: document.images.length,
        overflow: pages.flatMap((p, i) =>
          p.scrollHeight > p.clientHeight + 1 || p.scrollWidth > p.clientWidth + 1 ? [i+1] : [])
      }
    })
    if (failures.length || info.overflow.length || !info.pages)
      throw Error("Rapor düzeni veya kaynakları hatalı. " + JSON.stringify({failures, info}))
    await page.pdf({
      path: path.join(docs, "rapor.pdf"), format: "A4", preferCSSPageSize: true,
      printBackground: true, tagged: true, outline: true
    })
    console.log("Rapor hazır.", info)
  } finally {
    await browser.close()
  }
}
printReport().catch(e => {
  console.error(e.message)
  process.exitCode = 1
})
