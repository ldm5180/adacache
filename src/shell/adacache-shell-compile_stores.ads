--  Stored compiles.  Two steps lead to one: what a compile asks for has a few
--  lists of the sources such a compile read, and those sources as they are
--  now, by content, are its key.  A list is a hint and no more: a wrong one
--  leads to no entry.

with Adacache.Shell.Asks;
with Adacache.Shell.Files;
with Adacache.Shell.Stores;

package Adacache.Shell.Compile_Stores is

   type Stored is record
      Found, Intact, Keys_Equal : Boolean := False;
      Key                       : Digest_Text := [others => '0'];
      Sources                   : Word_List;
      Times                     : Word_List;          --  as an .ali has them
      Ali                       : Text;               --  blank
      Object                    : Files.Text_Access;  --  the caller's to free
   end record;

   function Find (S : Stores.Store; A : Asks.Ask) return Stored;

   --  The key of that ask with those sources as they are now, and their
   --  times; not Ok when one is not to be found or read.  Each time is read
   --  before what it is the time of: a source that is saved meanwhile then
   --  has a later time than the .ali will say, and is compiled again.
   procedure Make_Key
     (A       : Asks.Ask;
      Sources : Word_List;
      Key     : out Digest_Text;
      Times   : out Word_List;
      Ok      : out Boolean);

   procedure Keep
     (S           : Stores.Store;
      A           : Asks.Ask;
      Key         : Digest_Text;
      Sources     : Word_List;
      Ali, Object : String;
      Ok          : out Boolean);

   procedure Forget (S : Stores.Store; Key : Digest_Text);

end Adacache.Shell.Compile_Stores;
