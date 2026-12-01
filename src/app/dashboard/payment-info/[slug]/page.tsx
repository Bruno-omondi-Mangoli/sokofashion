import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { findMemberShop } from '@/features/shops/access';
import { setPaymentInstructionsAction } from '@/features/shops/payment-info-actions';
import { INSTRUCTIONS_MAX } from '@/features/shops/payment-instructions';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Payment details' };

type PaymentInfoPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ saved?: string; problem?: string }>;
};

const rowSchema = z.object({ payment_instructions: z.string().nullable() });

export default async function PaymentInfoPage({ params, searchParams }: PaymentInfoPageProps) {
  const { slug } = await params;
  const { saved, problem } = await searchParams;
  if (!SHOP_LINK_PATTERN.test(slug)) {
    notFound();
  }

  const supabase = await createSupabaseServerClient();
  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) {
    redirect('/login');
  }

  /* Someone who is not on this shop's team gets the same not found page as for a missing shop */
  const found = await findMemberShop(supabase, slug);
  if (!found) {
    notFound();
  }
  const { shop } = found;

  const { data: rowData } = await supabase
    .from('shops')
    .select('payment_instructions')
    .eq('id', shop.id)
    .maybeSingle();
  const row = rowSchema.safeParse(rowData);
  if (!row.success) {
    notFound();
  }

  /* Only used to decide what to show. The database refuses everybody except the owner. */
  const isOwner = shop.role === 'owner';

  return (
    <AppShell
      title="Payment details"
      userEmail={found.user.email}
      signOut={signOutAction}
      backHref="/dashboard"
      backLabel="Back to your shops"
    >
      {saved ? <Alert tone="success">Saved.</Alert> : null}
      {problem === 'long' ? (
        <Alert tone="error">
          That text is too long. Please keep it under {INSTRUCTIONS_MAX} characters.
        </Alert>
      ) : null}
      {problem === '1' ? (
        <Alert tone="error">That did not work. Only the owner can change this.</Alert>
      ) : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <p className="text-ink-soft text-base">
          Buyers read this on their order page, right above the box where they type their M-Pesa
          code. Say where to send the money, for example &quot;Buy Goods Till 123456, name Mama
          Njeri Fashion&quot;. It is shown as plain text to anyone who has an order reference, so
          only write details you are happy to share. Leave it empty to show nothing.
        </p>

        {isOwner ? (
          <form action={setPaymentInstructionsAction} className="flex flex-col gap-4">
            <input type="hidden" name="shopId" value={shop.id} />
            <input type="hidden" name="slug" value={shop.slug} />
            <label className="flex flex-col gap-1 text-base font-semibold">
              How buyers pay you (up to {INSTRUCTIONS_MAX} characters)
              <textarea
                name="text"
                rows={4}
                maxLength={INSTRUCTIONS_MAX}
                defaultValue={row.data.payment_instructions ?? ''}
                className="bg-paper text-ink border-line w-full rounded-lg border p-4 text-base font-normal"
              />
            </label>
            <button type="submit" className={buttonClasses('primary', 'w-full')}>
              Save
            </button>
          </form>
        ) : (
          <p className="text-ink text-base whitespace-pre-line">
            {row.data.payment_instructions ?? 'No text yet. Only the owner can change this.'}
          </p>
        )}
      </Card>
    </AppShell>
  );
}
