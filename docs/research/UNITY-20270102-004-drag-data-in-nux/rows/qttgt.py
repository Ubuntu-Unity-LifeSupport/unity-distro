#!/usr/bin/python3
# qttgt.py SECONDS - guest: a Qt window that takes a drop but is busy for SECONDS before it has dealt with it, so its answer to the source comes late
import sys, time
from PyQt5.QtCore import Qt
from PyQt5.QtWidgets import QApplication, QLabel
class W(QLabel):
    n = 0
    def dragEnterEvent(self, e): e.acceptProposedAction()
    def dropEvent(self, e):
        W.n += 1; u = e.mimeData().text().strip(); t = time.time()
        if W.n == 1: time.sleep(float(sys.argv[1]))
        e.acceptProposedAction(); print('drop %d at %.3f, answered %.3f: %s' % (W.n, t, time.time(), u[-40:]), flush=True)
a = QApplication(sys.argv[:1]); w = W('drop here'); w.setAcceptDrops(True); w.setWindowTitle('qttgt'); w.setAlignment(Qt.AlignCenter); w.resize(400, 300); w.move(760, 250); w.show(); a.exec_()
