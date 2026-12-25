package body Adacache.Records
  with SPARK_Mode
is

   ----------
   -- Head --
   ----------

   function Head (K : Kind; Length : Content_Length) return Head_Text
   is ([Code (K),
        Character'Val (Length / 2**24),
        Character'Val (Length / 2**16 mod 2**8),
        Character'Val (Length / 2**8 mod 2**8),
        Character'Val (Length mod 2**8)]);

   -----------------
   -- Lemma_Equal --
   -----------------

   --  Two texts of one length, alike letter by letter, are equal.
   procedure Lemma_Equal (A, B : String)
   with
     Ghost,
     Global => null,
     Pre    =>
       A'Length = B'Length
       and then A'Length <= Max_Content
       and then (for all I in A'Range => A (I) = B (B'First + (I - A'First))),
     Post   => A = B;

   procedure Lemma_Equal (A, B : String) is null;

   ---------------------
   -- Lemma_Injective --
   ---------------------

   procedure Lemma_Injective (K1, K2 : Kind; C1, C2, R1, R2 : String) is
      T1 : constant String := Image (K1, C1) & R1;
      T2 : constant String := Image (K2, C2) & R2;
      H1 : constant Head_Text := Head (K1, C1'Length);
      H2 : constant Head_Text := Head (K2, C2'Length);
   begin
      pragma Assert (T1 = T2);
      pragma Assert (for all I in H1'Range => H1 (I) = T1 (T1'First - 1 + I));
      pragma Assert (for all I in H2'Range => H2 (I) = T2 (T2'First - 1 + I));
      pragma Assert (H1 = H2);
      pragma Assert (C1'Length = C2'Length);
      pragma
        Assert
          (for all I in 0 .. C1'Length - 1 =>
             C1 (C1'First + I) = T1 (T1'First + Head_Length + I));
      pragma
        Assert
          (for all I in 0 .. C2'Length - 1 =>
             C2 (C2'First + I) = T2 (T2'First + Head_Length + I));
      Lemma_Equal (C1, C2);
      pragma Assert (R1'Length = R2'Length);
      pragma
        Assert
          (for all I in 0 .. R1'Length - 1 =>
             R1 (R1'First + I) = T1 (T1'First + Head_Length + C1'Length + I));
      pragma
        Assert
          (for all I in 0 .. R2'Length - 1 =>
             R2 (R2'First + I) = T2 (T2'First + Head_Length + C2'Length + I));
      Lemma_Equal (R1, R2);
   end Lemma_Injective;

   ----------
   -- Next --
   ----------

   procedure Next
     (Text  : String;
      From  : Positive;
      K     : out Kind;
      First : out Positive;
      Last  : out Natural;
      Ok    : out Boolean)
   is
      Length : Long_Long_Integer;
      Code   : Natural;
   begin
      K := Kind'First;
      First := 1;
      Last := 0;
      Ok := False;
      if From > Text'Last - Head_Length + 1 then
         return;
      end if;
      Length := Length_In (Head_Text (Text (From .. From + Head_Length - 1)));
      Code := Character'Pos (Text (From));
      if Code not in 1 .. Kind'Pos (Kind'Last) + 1
        or else Length > Max_Content
        or else Length > Long_Long_Integer (Text'Last - From - Head_Length + 1)
      then
         return;
      end if;
      K := Kind'Val (Code - 1);
      First := From + Head_Length;
      Last := First + Natural (Length) - 1;
      Ok := True;
   end Next;

end Adacache.Records;
