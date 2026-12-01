package main

import "testing"

func TestRunCommandExe(t *testing.T) {
	cases := map[string]string{
		`"C:\Work\Claude Code\Anticater Knob\app\AnticaterKnob.exe"`: `C:\Work\Claude Code\Anticater Knob\app\AnticaterKnob.exe`,
		`"C:\a b\x.exe" --flag`: `C:\a b\x.exe`,
		`C:\Tools\x.exe --flag`: `C:\Tools\x.exe`,
		`C:\Tools\x.exe`:        `C:\Tools\x.exe`,
		`  "C:\x.exe"  `:        `C:\x.exe`,
		`"C:\unterminated.exe`:  `C:\unterminated.exe`,
		`C:\Program Files\Anticater Knob\AnticaterKnob.exe`: `C:\Program Files\Anticater Knob\AnticaterKnob.exe`,
		`C:\Program Files\Knob\AnticaterKnob.EXE --min`:     `C:\Program Files\Knob\AnticaterKnob.EXE`,
		`C:\my.exes\x.exe`:                     `C:\my.exes\x.exe`,
		`C:\Ⱥ\AnticaterKnob.exe`:               `C:\Ⱥ\AnticaterKnob.exe`,
		"C:\\Tools\\AnticaterKnob.exe\t--flag": `C:\Tools\AnticaterKnob.exe`,
		``:                                     ``,
	}
	for in, want := range cases {
		if got := runCommandExe(in); got != want {
			t.Errorf("runCommandExe(%q) = %q, want %q", in, got, want)
		}
	}
}

func TestSamePath(t *testing.T) {
	if !samePath(`C:\Work\App\AnticaterKnob.exe`, `c:/work/app/ANTICATERKNOB.EXE`) {
		t.Error("case and slash direction should not matter")
	}
	if samePath(`C:\Old\AnticaterKnob.exe`, `C:\New\AnticaterKnob.exe`) {
		t.Error("different folders must not match")
	}
	if samePath(``, ``) {
		t.Error("an empty entry must not count as enabled")
	}
}
