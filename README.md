30m-freq-counter
----------------

A frequency counter for a 30m QRP CW transceiver. This could easily be generalized, but for now since this design is only being used in said 30m transceiver that it hasn't.

Schematic
=========

LaTeX sources for the circuit schematic are available in `latex/`. Still to come: generating the PDF and PNG files from that schematic.

Command to generate the PDF (and PNG once that's verified as working):

```
xelatex -synctex=1 -interaction=nonstopmode -shell-escape freq_counter.tex
```

TODO for docs:
==============

* Describe the frequency counter, how it works, how to use, etc.
* Pictures of the circuit.
* How it was built, and how others might build it.
* How to build and install the firmware.
* Ways to build this counter using a different PIC chip than the PIC16F15345.
* Details of frequency counter circuit designs and firmware this counter is derived from.
* Likely there are other items I'm overlooking.

LICENSE
=======

Apache v2.0, details later.

COPYRIGHT
=========

Jeremy Bingham (<jbingham@gmail.com>), 2019-2026. (Sort out any other details in this regard.)
