#!/bin/bash
dlint $1 --ast | xsltproc uml.xsl - | dot -Tpng > $(basename $1 .d).png
#dlint $1 --ast | xsltproc uml.xsl - | dot -Tpng | display -