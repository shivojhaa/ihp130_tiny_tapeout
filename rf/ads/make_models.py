#!/usr/bin/env python3
"""Build self-contained Verilog-A files of IHP's npn13G2 transistors, for Keysight ADS.

    python3 rf/ads/make_models.py $PDK_ROOT/ihp-sg13g2

Each file is the CMC VBIC 1.3 source from the open PDK with IHP's model card
written into it: size scaling, process corners, substrate network and the
temperature dependence of tf. Statistical mismatch is not included.
"""
import re
import sys
from pathlib import Path

HERE = Path(__file__).parent
DEVICES = {  # name: (largest Nx, largest emitter length in um or None, note, fitted range)
    "npn13G2": (10, None, "high speed, V_CE up to 1.6 V", "V_BE 0.65 to 0.96 V, V_CE 0.4 to 2.0 V, I_C below 3 mA * Nx"),
    "npn13G2l": (4, 2.5, "high speed with selectable length, V_CE up to 1.6 V", "V_BE 0.65 to 0.96 V, V_CE 0.4 to 2.0 V"),
    "npn13G2v": (4, 5.0, "higher voltage with selectable length, V_CE up to 2.2 V", "V_BE 0.65 to 0.84 V, V_CE 0.8 to 2.3 V"),
}
CORNERS = ("hbt_typ", "hbt_bcs", "hbt_wcs")
# Settings of the simulator interface that the generated module handles itself.
DROPPED = {"npn", "pnp", "type", "scale", "shrink", "gmin", "trise", "sw_noise", "sw_et"}
OVERRIDES = {"xrcx": "xrc", "xrci": "xrc", "xrbp": "xrc", "xrbx": "xrb", "xrbi": "xrb"}


def read(path):
    return path.read_text(encoding="latin-1").replace("\r", "")


def resolve(text, known):
    """Resolve `ifdef blocks for the names in known (name: defined or not)."""
    out, stack = [], []
    for line in text.split("\n"):
        word = line.split()
        key = word[0] if word else ""
        if key in ("`ifdef", "`ifndef"):
            if word[1] in known:
                stack.append(known[word[1]] == (key == "`ifdef"))
            else:
                raise SystemExit(f"unexpected {line.strip()}")
        elif key == "`else":
            stack[-1] = not stack[-1]
        elif key == "`endif":
            stack.pop()
        elif all(stack):
            out.append(line)
    return "\n".join(out)


def macro(text, name):
    """The full text of one `define, with its continuation lines."""
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if re.match(rf"\s*`define\s+{name}\b", line):
            j = i
            while lines[j].rstrip().endswith("\\"):
                j += 1
            block = lines[i:j + 1]
            shift = len(block[0]) - len(block[0].lstrip())
            return "\n".join(x[shift:].rstrip() for x in block)
    raise SystemExit(f"macro {name} not found")


def model_card(lib, name):
    """Parameters of .model in .subckt <name>, plus Rsub and Csub."""
    body = re.search(rf"^\.subckt {name} c b e bn\s*$(.*?)^\.ends", lib, re.M | re.S)[1]
    card = {k: v.strip().strip("'") for k, v in re.findall(r"^\+\s*(\w+)\s*=\s*(.+?)\s*$", body.split(".model")[1], re.M)}
    for part in ("Rsub", "Csub"):
        card[part] = re.search(rf"^{part} s1 bn [RC] = '(.+)'", body, re.M)[1]
    return card


def corner_table(lib):
    table = {}
    for corner in CORNERS:
        body = re.search(rf"^\.LIB {corner}\s*$(.*?)^\.ENDL", lib, re.M | re.S)[1]
        table[corner] = dict(re.findall(r"^\.param vbic_(\w+)\s*=\s*(\S+)", body, re.M))
    return table


def expression(text):
    """One ngspice expression in Verilog-A."""
    text = re.sub(r"\*\w+_fac_mm", "", text)                      # mismatch
    text = re.sub(r"\bvbic_(\w+)", r"k_\1", text)                 # corner factor
    text = text.replace("temper+273", "$temperature-0.15")       # temper is in degC
    while "**" in text:
        text, n = re.subn(r"(\((?:[^()]|\([^()]*\))*\))\*\*([\d.]+)", r"pow(\1,\2)", text)
        if not n:
            raise SystemExit(f"cannot translate {text}")
    return re.sub(r"pow\(\(([^()]*)\),", r"pow(\1,", text)


def build(pdk, name):
    vbic_dir = pdk / "libs.tech/verilog-a/vbic_1p3"
    source, general, standard = (read(vbic_dir / f) for f in (
        "vbic_1p3.va", "cmcGeneralMacrosAndDefines.va", "cmcStandardModelMacros.va"))
    models = pdk / "libs.tech/ngspice/models"
    card = model_card(read(models / "sg13g2_hbt_mod.lib"), name)
    corners = corner_table(read(models / "cornerHBT.lib"))
    max_nx, max_le, note, fitted = DEVICES[name]

    defaults = {m[0]: m[1] for m in re.findall(r"^`[MI]P[RI]\w+\(\s*(\w+)\s*,\s*([-+.\deE]+)", source, re.M)}
    core = {k: v for k, v in defaults.items() if k not in DROPPED | set(OVERRIDES)}
    limits = {"vbe_max", "vbc_max", "vce_max", "level"}
    unknown = set(card) - set(core) - limits - {"Rsub", "Csub"}
    if unknown:
        raise SystemExit(f"{name}: no VBIC parameter for {unknown}")

    text = resolve(source, {"threeTerminal": False, "fiveTerminal": False, "fourTerminal": True,
                            "__XYCE__": False, "__NGSPICE__": False, "insideADMS": False})
    branches = text[text.index("branch (b ,e )"):text.index("//\n//  Instance model parameters")]
    variables = text[text.index("real is_t,isrr_t"):text.index("analog begin : analogBlock")]
    variables = re.sub(r"^//.*\n", "", variables, flags=re.M).replace("shrinkL, ", "").replace("scaleFac, ", "").replace(", mMod", "").replace("real tVCrit;\n", "")
    body = text[text.index("analog begin : analogBlock"):text.rindex("endmodule")]

    # Parameters that only depend on the instance: evaluate them at every call,
    # so that sweeps and tuning always see the present values.
    def swap(old, new, count=1):
        nonlocal body
        if body.count(old) != count:
            raise SystemExit(f"{name}: expected {count} of {old!r}, found {body.count(old)}")
        body = body.replace(old, new)

    given = re.search(r"        if \(`TESTGIVEN\(npn\)\).*?VBICtype = `NPN;\n        end\n(?=\n)", body, re.S)[0]
    swap(given, "        VBICtype = 1;\n")
    pnjmaxi = re.search(r"        if \(\$param_given\(pnjmaxi\)\).*?\n        end\n", body, re.S)[0]
    swap(pnjmaxi, "        imaxMod  = pnjmaxi;\n")
    swap("    `INITIAL_MODEL\n", "")
    swap("    `INITIAL_INSTANCE\n", "")
    swap("        `SCALE\n        `SHRINKL\n        `GMIN\n", "        gminMod  = gmin;\n")
    swap("        tVCrit = $vt($temperature)*ln($vt($temperature)/(`CONSTroot2*is));\n", "")
    swap("        `MFACTOR_DEC\n", "")
    for name_x, name_all in OVERRIDES.items():
        res = "r" + name_x[2:]
        block = re.search(rf"        if \(`TESTGIVEN\({name_x}\)\).*?\n        end\n", body, re.S)[0]
        swap(block, f"        {res + '_t':<8} =  {res}*pow(rT,{name_all});\n")
    body = re.sub(r"[ ]*`MFACTOR_USE \* ", " ", body)
    body = re.sub(r"`MFACTOR_USE\*", "", body).replace("/`MFACTOR_USE", "")
    body = body.replace(",bfn,", f",{float(card['bfn']):.1f},")
    body = re.sub(r"^        (I\w+) += +\1;\n", "", body, flags=re.M)

    body = re.sub(r'"([\w ]+ noise)"', lambda m: '"' + m[1].replace(" ", "_") + '"', body)  # names without spaces

    equations = []
    for key, default in core.items():
        if key != "bfn":
            equations.append(f"        {key:<8} = {expression(card.get(key, default))};")
    factors = []
    for key in corners[CORNERS[0]]:
        typ, bcs, wcs = (corners[c][key] for c in CORNERS)
        factors.append(f"        k_{key:<6} = corner==1 ? {bcs} : (corner==2 ? {wcs} : {typ});")
    setup = "\n".join([
        "analog begin : analogBlock", "",
        "    //", "    //  IHP model card: corner factors, then parameters scaled with the emitter", "    //", "",
        "    begin : modelCard", *factors,
        *(["        El       = le*1.0e6;"] if max_le else []), *equations,
        f"        Rsub     = {expression(card['Rsub'])};",
        f"        Csub     = {expression(card['Csub'])};",
        "    end // modelCard", ""])
    swap("analog begin : analogBlock\n", setup)
    swap("    begin : loadDynamic\n", "    begin : substrateNetwork\n"
         "        I(b_sub) <+ V(b_sub)/Rsub;\n        I(b_sub) <+ ddt(Csub*V(b_sub));\n"
         "        if (sw_noise==1)\n"
         '            I(b_sub) <+ white_noise(4*`KB_VBIC*$temperature/Rsub,"Rsub_thermal_noise");\n'
         "    end // substrateNetwork\n\n    begin : loadDynamic\n")
    swap("if (sw_noise) begin", "if (sw_noise==1) begin")
    swap("-sw_et*power", "-selft*power")

    used, queue, library = [], [body], general + "\n" + standard + "\n" + source
    while queue:
        for m in re.findall(r"`(\w+)", queue.pop()):
            if m not in used and m not in ("define",):
                used.append(m)
                queue.append(macro(library, m))
    macros = "\n".join(macro(library, m) for m in sorted(used, key=lambda m: ("(" in macro(library, m).split("\n")[0], m)))

    names = [k for k in core if k != "bfn"]
    declared = ["real " + ",".join(names[i:i + 12]) + ";" for i in range(0, len(names), 12)]
    declared.append("real " + ",".join("k_" + k for k in corners[CORNERS[0]]) + (",El" if max_le else "") + ",Rsub,Csub;")
    length = [f"parameter real    le       = 2.5e-6 from [1.0e-6:{max_le}e-6];  // emitter length in m"] if max_le else []
    commit = (pdk / "COMMIT").read_text().strip()[:12] if (pdk / "COMMIT").exists() else "unknown"
    return "\n".join([
        f"// {name}: SiGe HBT of IHP SG13G2 for Keysight ADS, {note}.",
        "//",
        f"// Generated by make_models.py from IHP-Open-PDK {commit}. Do not edit by hand.",
        "// Equations: CMC VBIC 1.3, Educational Community License 2.0 (LICENSE-VBIC.txt).",
        "// Parameters: Copyright 2023 IHP PDK Authors, Apache License 2.0 (LICENSE-IHP.txt).",
        "// Changes to VBIC: IHP's parameters and substrate network are built in, unused",
        "// options are removed, and every value is worked out again at each evaluation.",
        "//",
        f"// Fitted by IHP for {fitted}, -40 to 125 degC.",
        "// Pins: collector, base, emitter, substrate.", "",
        '`include "disciplines.vams"', "", macros, "",
        f"module {name}(c,b,e,bn);",
        "inout       c,b,e,bn;",
        "electrical  c,b,e,bn;",
        "electrical  s;                               // VBIC substrate node, tied to bn by Rsub and Csub",
        "thermal     dt;                              // local temperature rise",
        "electrical  cx,ci,bx,bi,ei,bp,si,xf1,xf2;    // internal nodes", "",
        f"parameter real    Nx       = 1 from [1:{max_nx}];       // number of emitters",
        *length,
        "parameter integer corner   = 0 from [0:2];        // 0 typical, 1 best (fast), 2 worst (slow)",
        "parameter real    trise    = 0.0;                 // extra device temperature in degC",
        "parameter integer selft    = 1 from [0:1];        // self-heating",
        "parameter integer sw_nqs   = 0 from [0:1];        // excess phase",
        "parameter integer sw_noise = 1 from [0:1];        // noise",
        "parameter real    gmin     = 1.0e-12 from [0:inf);  // leakage added across each junction in S", "",
        branches.rstrip(), "branch (s ,bn)        b_sub;           // substrate network", "",
        *declared, variables.strip(), "", re.sub(r"\n{3,}", "\n\n", body).rstrip(), "endmodule", ""])


def main():
    pdk = Path(sys.argv[1])
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else HERE
    for name in DEVICES:
        (out / f"{name}.va").write_text(build(pdk, name))
        print(out / f"{name}.va")
    (out / "LICENSE-VBIC.txt").write_text(read(pdk / "libs.tech/verilog-a/vbic_1p3/LICENSE.txt"))


if __name__ == "__main__":
    main()
