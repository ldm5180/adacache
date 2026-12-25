--  The command line.

with Adacache.Shell.Inputs;

package Adacache.Shell.Options is

   type Action_Kind is
     (Run, Compile, Config, Stats, Why, Clear, Help, Version, Wrong);

   type Parsed is record
      Action  : Action_Kind := Wrong;
      Problem : Text;             --  what is wrong
      Request : Inputs.Request;   --  for Stats, Why and Clear, a name alone;
      --  for Compile and Config, a command
      Root    : Text;             --  for those two, whole, "" when not given
      Only    : Text;             --  the same
      Output  : Text;             --  for Config, whole
      Expire  : Text;
      Recheck : Text;
   end record;

   function Parse (Words : Word_List; Working_Dir : String) return Parsed;

   function Help_Text return String;

end Adacache.Shell.Options;
