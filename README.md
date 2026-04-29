<div align="center">

<img src="https://img.shields.io/badge/Ruby-CC342D?style=for-the-badge&logo=ruby&logoColor=white" />
<img src="https://img.shields.io/badge/GTK3-4A90D9?style=for-the-badge&logo=gnome&logoColor=white" />
<img src="https://img.shields.io/badge/Platform-Windows-0078D6?style=for-the-badge&logo=windows&logoColor=white" />
<img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" />

# 📄 Only PDF

**A lightweight desktop application for Windows to manage, convert, merge, and view PDF files — all from a clean and intuitive GUI.**

</div>

---

## ✨ Features

- **Image to PDF** — Convert a single JPG or PNG image into a PDF file instantly.
- **Multiple Images to PDF** — Combine several images into a single multi-page PDF document.
- **Merge PDFs** — Join multiple PDF files into one, preserving all pages and order.
- **PDF Viewer** — Open and navigate any PDF directly inside the app, with zoom controls and page navigation.
- **Auto output folder** — All generated PDFs are automatically saved to a `PDFS/` folder in the app directory. The folder is created automatically if it doesn't exist.
- **Drag & Drop support** — Drag files directly into the app window for a frictionless workflow.

---

## 🖥️ Platform

> **Only PDF currently runs on Windows only.**

The application relies on GTK3 bindings for Ruby and the Windows-native file explorer integration (`explorer`). Cross-platform support is not available at this time.

---

## 📦 Requirements

- [Ruby](https://rubyinstaller.org/) (recommended: Ruby 3.x via RubyInstaller for Windows)
- The following gems:

```
gtk3
combine_pdf
prawn
poppler (optional, required for the PDF Viewer)
```

---

## 🚀 Installation

**1. Clone the repository**

```bash
git clone https://github.com/your-username/only-pdf.git
cd only-pdf
```

**2. Install dependencies**

```bash
gem install gtk3 combine_pdf prawn
```

For PDF viewing support, also install:

```bash
gem install poppler
```

> ⚠️ The `poppler` gem requires the Poppler native library. On Windows, it is recommended to install it via [MSYS2](https://www.msys2.org/) or the RubyInstaller DevKit.

**3. Run the application**

```bash
ruby main.rbw
```

---

## 📁 Output

All generated PDF files are saved to the `PDFS/` folder located in the same directory as `main.rbw`. This folder is created automatically on first run if it does not exist.

```
only-pdf/
├── main.rbw
└── PDFS/
    └── your_generated_files.pdf
```

---

## 🧰 Tech Stack

| Technology | Purpose |
|---|---|
| Ruby | Core language |
| GTK3 (`gtk3` gem) | Desktop GUI framework |
| Prawn (`prawn` gem) | PDF generation from images |
| CombinePDF (`combine_pdf` gem) | PDF merging |
| Poppler (`poppler` gem) | PDF rendering and viewing |

---

## 📸 Screenshots

> Coming soon.

---

## 📝 License

This project is licensed under the [MIT License](LICENSE).

---

<div align="center">
  Made with ❤️ and Ruby
</div>
