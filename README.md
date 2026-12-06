# Digital Design and Computer Architecture: Study Notes

Independent learning companion to [Digital Design and Computer Architecture](https://www.sciencedirect.com/science/book/9780123704979) by David Money Harris and Sarah L. Harris. Follows the original MIPS-oriented first edition. Later ARM and RISC-V editions are not used as the baseline.

The Pages reader has not been published. Read the Markdown chapters below, or run the same site locally.

## How to study

Read the chapter for the idea, then run the same lab in Python and Rust. Predict the result first. Change one assumption (such as the workload or failure schedule) and explain what changed. The labs are deliberately small teaching models, not production implementations.

- [Runnable examples and prerequisites](examples/README.md)
- Chapter index below. The browser reader uses the same `chapters.json` for its sidebar, section navigation, and search.

To run the reader on your computer, clone the repo and run:

```sh
python3 -m http.server 8000
```

Open [localhost:8000](http://localhost:8000/). If the browser cannot load the syntax-highlighting or Markdown libraries, the Markdown chapters are still available directly in the repository.

## Chapters

- [1. From Zero to One](chapters/1-from-zero-to-one.md)
- [2. Combinational Logic Design](chapters/2-combinational-logic-design.md)
- [3. Sequential Logic Design](chapters/3-sequential-logic-design.md)
- [4. Hardware Description Languages](chapters/4-hardware-description-languages.md)
- [5. Digital Building Blocks](chapters/5-digital-building-blocks.md)
- [6. Architecture](chapters/6-architecture.md)
- [7. Microarchitecture](chapters/7-microarchitecture.md)
- [8. Memory Systems](chapters/8-memory-systems.md)
- [Appendix A: Digital System Implementation](chapters/a-digital-system-implementation.md)
- [Appendix B: MIPS Instructions](chapters/b-mips-instructions.md)

## Attribution

The notes, exercises, and code here are original study material. They are not the textbook or the publisher's code, figures, or exercises. The book title and authors identify the reference. The [MIT license](LICENSE) applies only to original material in this repository.
