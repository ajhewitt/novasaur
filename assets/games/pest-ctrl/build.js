#!/usr/bin/env node
// Makes pictures and the print sheet out of box.html, see assets/common/box.js.
//
//   node build.js [folder]           writes to build/output/pest-ctrl if there is no folder
'use strict';
require('../../common/box.js')(__dirname, process.argv[2]);
