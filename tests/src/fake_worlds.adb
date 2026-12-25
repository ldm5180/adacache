with Ada.Strings.Unbounded;

with Adacache.Shell.Processes;

package body Fake_Worlds is

   overriding
   procedure Gather
     (W : in out Fake;
      R : Adacache.Shell.Inputs.Request;
      G : out Adacache.Shell.Inputs.Gathered)
   is
      pragma Unreferenced (R);
   begin
      W.Gathers := W.Gathers + 1;
      W.Elapsed := W.Elapsed + Gathering;
      G := (others => <>);
      G.Ok := W.Problem = "";
      G.Problem := W.Problem;
      if W.Edited and then W.Gathers > 1 then
         G.Stamp := [others => '1'];
      end if;
   end Gather;

   overriding
   procedure Run_Boxed
     (W : in out Fake; G : Adacache.Shell.Inputs.Gathered; R : out Runs.Ran)
   is
      pragma Unreferenced (G);
   begin
      W.Boxed := W.Boxed + 1;
      W.Time := W.Time + 3_600;
      W.Elapsed := W.Elapsed + Running;
      R :=
        (Code        =>
           (if W.Box_Starts
            then W.Code
            else Adacache.Shell.Processes.Not_Started),
         Took        => Running,
         Output_Kept => W.Output_Kept,
         others      => <>);
   end Run_Boxed;

   overriding
   procedure Run_Plainly
     (W : in out Fake; R : Adacache.Shell.Inputs.Request; Code : out Integer)
   is
      pragma Unreferenced (R);
   begin
      W.Plainly := W.Plainly + 1;
      Code := W.Code;
   end Run_Plainly;

   overriding
   procedure Keep
     (W : in out Fake; Pass : Adacache.Shell.Stores.Kept; Ok : out Boolean) is
   begin
      W.Kept := W.Kept + 1;
      W.Kept_Start := Pass.Started;
      Ok := True;
   end Keep;

   overriding
   procedure Forget (W : in out Fake; Key : Digest_Text) is
      pragma Unreferenced (Key);
   begin
      W.Forgets := W.Forgets + 1;
   end Forget;

   overriding
   procedure Stop (W : in out Fake; Name, Reason : String) is
      pragma Unreferenced (Name, Reason);
   begin
      W.Stops := W.Stops + 1;
   end Stop;

   overriding
   procedure Note
     (W    : in out Fake;
      What : Adacache.Journal.Event;
      Name : String;
      G    : Adacache.Shell.Inputs.Gathered)
   is
      pragma Unreferenced (Name, G);
   begin
      W.Last := What;
   end Note;

   overriding
   procedure Say (W : in out Fake; Line : String) is
   begin
      Ada.Strings.Unbounded.Append (W.Said, Line & ASCII.LF);
   end Say;

end Fake_Worlds;
