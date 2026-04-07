(***
Juice Mixer PLC Program (IEC 61131-3 Structured Text)
Equipment:
- Inlet valve + feed pump
- Mixer motor
- Level switches: LL (low-low), L (target level), HH (high-high)
- Outlet valve
- Drain valve

Sequence:
1) IDLE -> wait for Start command and tank at LL (empty/near-empty).
2) FILL -> open inlet valve + run inlet pump until L is reached.
          If HH trips, stop filling and go to FAULT.
3) MIX -> run mixer for preset time.
4) DISCHARGE -> open outlet valve until LL indicates empty.
5) Complete -> return to IDLE.

Drain command can be used from IDLE for cleaning/maintenance.
*** )

PROGRAM JuiceMixer
VAR
    (* Inputs *)
    StartPB      : BOOL;   (* Start pushbutton *)
    StopPB       : BOOL;   (* Stop pushbutton / normal stop *)
    ResetPB      : BOOL;   (* Fault reset *)
    DrainCmd     : BOOL;   (* Manual drain request *)

    LL           : BOOL;   (* Low-low level switch: TRUE when tank is at/under LL *)
    L            : BOOL;   (* Mid/target level switch *)
    HH           : BOOL;   (* High-high level switch *)

    (* Outputs *)
    InletValve   : BOOL;
    FeedPump     : BOOL;
    MixerMotor   : BOOL;
    OutletValve  : BOOL;
    DrainValve   : BOOL;

    (* Internal controls *)
    State        : INT := 0;      (* 0=IDLE,10=FILL,20=MIX,30=DISCHARGE,40=DRAIN,99=FAULT *)
    Fault        : BOOL := FALSE;

    MixTime      : TIME := T#60s; (* Configure as needed *)
    MixTimer     : TON;
END_VAR

(* Default all outputs OFF each scan; state logic will enable required outputs *)
InletValve  := FALSE;
FeedPump    := FALSE;
MixerMotor  := FALSE;
OutletValve := FALSE;
DrainValve  := FALSE;

(* Global stop handling *)
IF StopPB THEN
    State := 0;
END_IF;

(* Fault reset *)
IF ResetPB THEN
    Fault := FALSE;
    IF State = 99 THEN
        State := 0;
    END_IF;
END_IF;

(* HH protection always active *)
IF HH AND (State = 10) THEN
    Fault := TRUE;
    State := 99;
END_IF;

CASE State OF

    0:  (* IDLE *)
        MixTimer(IN := FALSE, PT := MixTime);

        (* Optional manual drain from IDLE *)
        IF DrainCmd THEN
            State := 40;
        ELSIF StartPB AND (NOT Fault) AND LL THEN
            (* Start only when tank is empty/near empty *)
            State := 10;
        END_IF;

    10: (* FILL *)
        (* Interlocks: never fill when HH active *)
        IF NOT HH THEN
            InletValve := TRUE;
            FeedPump   := TRUE;
        END_IF;

        (* Reached target level *)
        IF L THEN
            State := 20;
        END_IF;

    20: (* MIX *)
        MixerMotor := TRUE;
        MixTimer(IN := TRUE, PT := MixTime);

        IF MixTimer.Q THEN
            MixTimer(IN := FALSE, PT := MixTime);
            State := 30;
        END_IF;

    30: (* DISCHARGE *)
        OutletValve := TRUE;

        (* Discharge until tank returns to LL *)
        IF LL THEN
            State := 0;
        END_IF;

    40: (* DRAIN/CLEANOUT *)
        DrainValve := TRUE;

        (* End drain when command released and LL reached *)
        IF (NOT DrainCmd) AND LL THEN
            State := 0;
        END_IF;

    99: (* FAULT *)
        (* All outputs remain OFF due to defaults.
           ResetPB required to clear fault. *)
        MixTimer(IN := FALSE, PT := MixTime);

ELSE
    State := 99;
END_CASE;

END_PROGRAM
