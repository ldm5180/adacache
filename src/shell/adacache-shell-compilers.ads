--  Which compiler a compile would use: a digest of all it is made of.

with Adacache.Shell.Stores;

package Adacache.Shell.Compilers is

   type Compiler is record
      Ok      : Boolean := False;
      Problem : Text;  --  why not
      Digest  : Digest_Text := [others => '0'];
      Runtime : Text;  --  the folder of the sources that come with it
   end record;

   --  The GCC driver at that path, with the GNAT and the assembler it would
   --  run.  Hashing them takes a good part of a second, so the digest is kept
   --  in the store, and made again when the inode, the size or the change
   --  time of any of the files, or of a folder they are in, is another.
   procedure Find (S : Stores.Store; Driver : String; Found : out Compiler);

end Adacache.Shell.Compilers;
