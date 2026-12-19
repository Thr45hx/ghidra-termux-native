// Headless helper: decompile functions by name or address (script args) and print C to stdout.
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.*;
import ghidra.program.model.listing.*;
import ghidra.program.model.address.Address;
public class DecompileFunc extends GhidraScript {
  @Override public void run() throws Exception {
    DecompInterface d = new DecompInterface(); d.openProgram(currentProgram);
    for (String a : getScriptArgs()) {
      Function f = null;
      for (Function g : currentProgram.getFunctionManager().getFunctions(true)) if (g.getName().equals(a)) { f = g; break; }
      if (f == null) { Address ad = toAddr(a); f = getFunctionContaining(ad); }
      if (f == null) { println("NOFUNC " + a); continue; }
      DecompileResults r = d.decompileFunction(f, 120, monitor);
      println("=== " + f.getName() + " @ " + f.getEntryPoint() + (r.decompileCompleted() ? "" : " FAILED: " + r.getErrorMessage()));
      if (r.decompileCompleted()) println(r.getDecompiledFunction().getC());
    }
    d.dispose();
  }
}
