function AttemptAccess(actor, menu, slice)
	actor:SetNumberValue("VW_AttemptAccess", ToMovableObject(slice.OriginalSource).UniqueID);
end