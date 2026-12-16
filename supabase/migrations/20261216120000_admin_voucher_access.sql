-- Owners and admins manage vouchers and product loyalty points. Staff cannot.

CREATE OR REPLACE FUNCTION public.is_voucher_owner()
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role IN ('owner', 'admin')
      AND active
  );
$function$;

CREATE OR REPLACE FUNCTION public.protect_product_points()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO ''
  AS $function$
BEGIN
    IF NEW.points IS DISTINCT FROM OLD.points
       AND NOT EXISTS (
           SELECT 1
           FROM public.profiles
           WHERE id = auth.uid()
             AND role IN ('owner', 'admin')
             AND active = true
       )
    THEN
        RAISE EXCEPTION
            'Only active owners and admins can change product loyalty points.';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.protect_voucher_status()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SET search_path TO ''
  AS $function$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'Active' AND NOT public.is_voucher_owner() THEN
            RAISE EXCEPTION 'Only owners and admins can set voucher status.';
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.status IS DISTINCT FROM OLD.status AND NOT public.is_voucher_owner() THEN
            RAISE EXCEPTION 'Only owners and admins can change voucher status.';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;